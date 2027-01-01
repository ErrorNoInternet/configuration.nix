#!/usr/bin/env python3

import argparse
import bisect
import csv
import curses
import datetime
import glob
import json
import math
import os
import re
import runpy
import sqlite3
import sys
import time

HOME = os.path.expanduser("~")
CACHE_DIR = os.path.join(HOME, ".cache", "tally")
CACHE_PATH = os.path.join(CACHE_DIR, "file-cache-v1.json")
CACHE_VERSION = 1

PRICE_STORE = os.path.join(HOME, ".pi", "agent", "models-store.json")


class Pricer:
    def __init__(self):
        self.by_prov = {}
        self.any_id = {}
        try:
            with open(PRICE_STORE) as fh:
                store = json.load(fh)
            for prov, val in store.items():
                for m in val.get("models", []) or []:
                    mid = str(m.get("id", "")).lower()
                    cost = m.get("cost")
                    if mid and isinstance(cost, dict):
                        self.by_prov[(prov.lower(), mid)] = cost
                        self.any_id.setdefault(mid, cost)
        except Exception:
            pass
        self.missing = set()

    @staticmethod
    def _variants(model):
        m = (model or "").lower().strip()
        out = [m]
        if "[1m]" in m:
            out.append(m.replace("[1m]", ""))
        if "/" in m:
            out.append(m.split("/", 1)[1])
        for v in list(out):
            n = re.sub(r"-\d{8}$", "", v)
            if n != v:
                out.append(n)
        res = []
        for v in out:
            if v and v not in res:
                res.append(v)
        return res

    def lookup(self, provider, model):
        prov = (provider or "").lower()
        aliases = [prov]
        if prov in ("claude-code", "claude-opencode", "claude-bridge"):
            aliases.append("anthropic")
        for mid in self._variants(model):
            for a in aliases:
                c = self.by_prov.get((a, mid))
                if c:
                    return c
        for mid in self._variants(model):
            c = self.any_id.get(mid)
            if c:
                return c
        for mid in self._variants(model):
            for pref in ("openai/", "anthropic/", "deepseek/"):
                c = self.any_id.get(pref + mid)
                if c:
                    return c
        return None

    def estimate(self, provider, model, inp, out, cr, cw):
        c = self.lookup(provider, model)
        if not c:
            if model and model not in self.missing and not str(model).startswith("<"):
                self.missing.add(model)
            return 0.0
        ctx = inp + cr + cw
        tiers = c.get("tiers") or []
        chosen = c
        for t in tiers:
            if isinstance(t, dict) and ctx > (t.get("inputTokensAbove") or 0):
                chosen = t

        def g(k):
            try:
                return float(chosen.get(k) or 0)
            except Exception:
                return 0.0
        return (inp * g("input") + out * g("output") + cr * g("cacheRead") + cw * g("cacheWrite")) / 1e6

PRICER = Pricer()


def parse_iso_ms(s):
    if not s:
        return None
    try:
        if isinstance(s, (int, float)):
            return int(s)
        t = str(s).replace("Z", "+00:00")
        return int(datetime.datetime.fromisoformat(t).timestamp() * 1000)
    except Exception:
        return None


def file_mtime_ms(path):
    try:
        return int(os.stat(path).st_mtime * 1000)
    except Exception:
        return 0

PI_AUX_MARKERS = (
    b'"type":"compaction"', b'"type": "compaction"',
    b'"type":"branch_summary"', b'"type": "branch_summary"',
    b'"type":"usage"', b'"type": "usage"',
)


def parse_pi_file(path):
    records = []
    session_id = ""
    try:
        with open(path, "rb") as fh:
            first = fh.readline()
            try:
                h = json.loads(first)
                if isinstance(h, dict) and h.get("type") == "session" and h.get("id"):
                    session_id = str(h["id"])
            except Exception:
                pass
            fh.seek(0)
            for line in fh:
                is_asst = (b'"role":"assistant"' in line or b'"role": "assistant"' in line)
                is_aux = False
                if not is_asst:
                    if len(line) > 2_000_000:
                        continue
                    for mk in PI_AUX_MARKERS:
                        if mk in line:
                            is_aux = True
                            break
                if not is_asst and not is_aux:
                    continue
                try:
                    d = json.loads(line)
                except Exception:
                    continue
                if not isinstance(d, dict):
                    continue
                t = d.get("type")
                if t == "message":
                    if not is_asst:
                        continue
                    m = d.get("message") or {}
                    if not isinstance(m, dict) or m.get("role") != "assistant":
                        continue
                    u = m.get("usage")
                    if not isinstance(u, dict) or not m.get("provider") or not m.get("model"):
                        continue
                    ts = m.get("timestamp")
                    if not isinstance(ts, (int, float)):
                        ts = parse_iso_ms(d.get("timestamp"))
                    ts = int(ts) if ts else file_mtime_ms(path)
                    cost = u.get("cost")
                    if isinstance(cost, dict):
                        cost = cost.get("total") or 0
                    cost = float(cost or 0)
                    inp = int(u.get("input") or 0)
                    out = int(u.get("output") or 0)
                    cr = int(u.get("cacheRead") or 0)
                    cw = int(u.get("cacheWrite") or 0)
                    records.append([ts, "pi", str(m["provider"]), str(m["model"]), cost, inp, out, cr, cw, session_id, 1])
                elif t in ("compaction", "branch_summary", "usage"):
                    u = d.get("usage")
                    if not isinstance(u, dict):
                        continue
                    cost = u.get("cost")
                    if isinstance(cost, dict):
                        cost = cost.get("total") or 0
                    cost = float(cost or 0)
                    inp = int(u.get("input") or 0)
                    out = int(u.get("output") or 0)
                    cr = int(u.get("cacheRead") or 0)
                    cw = int(u.get("cacheWrite") or 0)
                    if inp == 0 and out == 0 and cr == 0 and cw == 0 and cost == 0:
                        continue
                    ts = parse_iso_ms(d.get("timestamp")) or file_mtime_ms(path)
                    prov = d.get("provider") if isinstance(d.get("provider"), str) and d.get("provider") else "Tools"
                    model = d.get("model") if isinstance(d.get("model"), str) and d.get("model") else "summaries"
                    sid = str(d.get("id") or "")
                    records.append([ts, "pi-aux:" + sid, prov, model, cost, inp, out, cr, cw, session_id, 0])
    except Exception:
        pass
    return session_id, records


def parse_claude_file(path, provider):
    records = []
    session_id = ""
    try:
        with open(path, "rb") as fh:
            for line in fh:
                if b'"usage"' not in line or b'assistant' not in line:
                    continue
                try:
                    d = json.loads(line)
                except Exception:
                    continue
                if not isinstance(d, dict):
                    continue
                if d.get("type") not in ("assistant", None):
                    continue
                m = d.get("message")
                if not isinstance(m, dict) or m.get("role") != "assistant":
                    continue
                u = m.get("usage")
                if not isinstance(u, dict):
                    continue
                model = m.get("model") or ""
                if not model or model == "<synthetic>":
                    continue
                inp = int(u.get("input_tokens") or 0)
                out = int(u.get("output_tokens") or 0)
                cr = int(u.get("cache_read_input_tokens") or 0)
                cw = int(u.get("cache_creation_input_tokens") or 0)
                if inp == 0 and out == 0 and cr == 0 and cw == 0:
                    continue
                ts = parse_iso_ms(d.get("timestamp")) or file_mtime_ms(path)
                sid = str(d.get("sessionId") or "")
                if sid:
                    session_id = sid
                mid = str(m.get("id") or d.get("uuid") or "")
                cost = PRICER.estimate(provider, model, inp, out, cr, cw)
                records.append([ts, "claude:" + mid if mid else "", provider, str(model), cost, inp, out, cr, cw, session_id or path, 1])
    except Exception:
        pass
    return session_id, records


def parse_codex_file(path):
    records = []
    session_id = ""
    model = ""
    prev_total = None
    try:
        with open(path, "rb") as fh:
            for line in fh:
                if b'token_count' not in line and b'turn_context' not in line and b'session_meta' not in line:
                    continue
                try:
                    d = json.loads(line)
                except Exception:
                    continue
                if not isinstance(d, dict):
                    continue
                t = d.get("type")
                p = d.get("payload") or {}
                if not isinstance(p, dict):
                    continue
                if t == "session_meta":
                    session_id = str(p.get("id") or session_id)
                    if p.get("model"):
                        model = str(p["model"])
                elif t == "turn_context":
                    if p.get("model"):
                        model = str(p["model"])
                elif t == "event_msg" and p.get("type") == "token_count":
                    info = p.get("info") or {}
                    total = info.get("total_token_usage")
                    last = info.get("last_token_usage")
                    delta = None
                    if isinstance(total, dict):
                        keys = ("input_tokens", "cached_input_tokens", "output_tokens", "reasoning_output_tokens")
                        cur = {k: int(total.get(k) or 0) for k in keys}
                        if prev_total is None:
                            delta = cur
                        else:
                            delta = {k: cur[k] - prev_total[k] for k in keys}
                            if any(delta[k] < 0 for k in keys):
                                delta = cur
                        prev_total = cur
                    elif isinstance(last, dict):
                        delta = {
                            "input_tokens": int(last.get("input_tokens") or 0),
                            "cached_input_tokens": int(last.get("cached_input_tokens") or 0),
                            "output_tokens": int(last.get("output_tokens") or 0),
                            "reasoning_output_tokens": int(last.get("reasoning_output_tokens") or 0),
                        }
                    if not delta:
                        continue
                    raw_in = delta["input_tokens"]
                    cached = min(delta["cached_input_tokens"], raw_in) if raw_in > 0 else delta["cached_input_tokens"]
                    fresh = max(0, raw_in - cached) if raw_in >= cached else 0
                    out = delta["output_tokens"]
                    if fresh == 0 and cached == 0 and out == 0:
                        continue
                    ts = parse_iso_ms(d.get("timestamp")) or file_mtime_ms(path)
                    mdl = model or "unknown"
                    cost = PRICER.estimate("openai-codex", mdl, fresh, out, cached, 0)
                    records.append([ts, "codex", "openai-codex", mdl, cost, fresh, out, cached, 0, session_id or path, 1])
    except Exception:
        pass
    return session_id, records


def parse_opencode_archive_file(path):
    records = []
    session_id = ""
    try:
        with open(path) as fh:
            d = json.load(fh)
        if not isinstance(d, dict):
            return "", []
        info = d.get("info") or {}
        session_id = str(info.get("id") or "")
        default_model = info.get("model") or {}
        for m in d.get("messages") or []:
            if not isinstance(m, dict):
                continue
            if m.get("type") != "assistant" and m.get("role") != "assistant":
                continue
            mdl = m.get("model") or default_model
            if not isinstance(mdl, dict):
                continue
            mid = mdl.get("id") or mdl.get("modelID")
            prov = mdl.get("providerID") or mdl.get("provider")
            if not mid or not prov:
                continue
            tok = m.get("tokens") or {}
            cache = tok.get("cache") or {}
            inp = int(tok.get("input") or 0)
            out = int(tok.get("output") or 0)
            cr = int(cache.get("read") or 0)
            cw = int(cache.get("write") or 0)
            cost = float(m.get("cost") or 0)
            if inp == 0 and out == 0 and cr == 0 and cw == 0 and cost == 0:
                continue
            created = (m.get("time") or {}).get("created") or (m.get("time") or {}).get("completed")
            ts = int(created) if isinstance(created, (int, float)) else file_mtime_ms(path)
            mid_key = str(m.get("id") or "")
            records.append([ts, "opencode:" + mid_key if mid_key else "", str(prov), str(mid), cost, inp, out, cr, cw, session_id or path, 1])
    except Exception:
        pass
    return session_id, records


def collect_opencode_db(records):
    db = os.path.join(HOME, ".local", "share", "opencode", "opencode.db")
    if not os.path.exists(db):
        return
    try:
        con = sqlite3.connect("file:%s?mode=ro" % db, uri=True, timeout=2.0)
        cur = con.cursor()
        cur.execute("SELECT id, session_id, data FROM session_message WHERE type='assistant'")
        for mid, sid, data in cur.fetchall():
            try:
                d = json.loads(data)
            except Exception:
                continue
            mdl = d.get("model") or {}
            midl = mdl.get("id")
            prov = mdl.get("providerID")
            if not midl or not prov:
                continue
            tok = d.get("tokens") or {}
            cache = tok.get("cache") or {}
            inp = int(tok.get("input") or 0)
            out = int(tok.get("output") or 0)
            cr = int(cache.get("read") or 0)
            cw = int(cache.get("write") or 0)
            cost = float(d.get("cost") or 0)
            if inp == 0 and out == 0 and cr == 0 and cw == 0 and cost == 0:
                continue
            created = (d.get("time") or {}).get("created")
            ts = int(created) if isinstance(created, (int, float)) else int(time.time() * 1000)
            records.append([ts, "opencode:" + str(mid), str(prov), str(midl), cost, inp, out, cr, cw, str(sid), 1])
        con.close()
    except Exception:
        pass


def collect_extra(records):
    for path in sorted(glob.glob(os.path.join(HOME, ".config", "tally", "sources", "*.py"))):
        try:
            runpy.run_path(path)["collect"](records, parse_iso_ms)
        except Exception as error:
            print(f"failed to load source {path}: {error}", file=sys.stderr)


def norm_claude_model(model):
    m = str(model or "")
    for suffix in ("[1m]", "[2m]"):
        if m.endswith(suffix):
            m = m[: -len(suffix)]
    return m.strip()


def dedupe_bridged_claude(records):
    bucket = {}
    for i, r in enumerate(records):
        ts, key, prov, model, cost, inp, out, cr, cw, sid, msgs = r
        if (key == "pi" or (isinstance(key, str) and key.startswith("pi-aux:"))) and prov == "claude-bridge" and (inp + out + cr + cw) > 0:
            bucket.setdefault((norm_claude_model(model), inp, out, cr, cw), []).append((int(ts), i))
    if not bucket:
        return records
    for arr in bucket.values():
        arr.sort()
    used = set()
    drop = set()
    cc = []
    for i, r in enumerate(records):
        ts, key, prov, model, cost, inp, out, cr, cw, sid, msgs = r
        if isinstance(key, str) and key.startswith("claude:") and (inp + out + cr + cw) > 0:
            cc.append((int(ts), i))
    cc.sort()
    TRANSCRIPT_LAG_WINDOW_MS = 300000
    for ts, i in cc:
        r = records[i]
        k = (norm_claude_model(r[3]), r[5], r[6], r[7], r[8])
        arr = bucket.get(k)
        if not arr:
            continue
        j = bisect.bisect_left(arr, (ts - TRANSCRIPT_LAG_WINDOW_MS, -1))
        best = None
        while j < len(arr) and arr[j][0] <= ts + TRANSCRIPT_LAG_WINDOW_MS:
            if arr[j][1] not in used:
                d = abs(arr[j][0] - ts)
                if best is None or d < best[0]:
                    best = (d, arr[j][1])
            j += 1
        if best is not None:
            used.add(best[1])
            drop.add(i)
    if not drop:
        return records
    return [r for i, r in enumerate(records) if i not in drop]


def walk_files(root, suffix):
    out = []
    if not os.path.isdir(root):
        return out
    for dp, dn, fn in os.walk(root):
        for n in fn:
            if n.endswith(suffix):
                out.append(os.path.join(dp, n))
    return out


def collect_all(use_cache=True, progress=None):
    os.makedirs(CACHE_DIR, exist_ok=True)
    cache = {}
    if use_cache and os.path.exists(CACHE_PATH):
        try:
            with open(CACHE_PATH) as fh:
                raw = json.load(fh)
            if isinstance(raw, dict) and raw.get("version") == CACHE_VERSION and isinstance(raw.get("files"), dict):
                cache = raw["files"]
        except Exception:
            cache = {}

    tasks = []
    for p in walk_files(os.path.join(HOME, ".pi", "agent", "sessions"), ".jsonl"):
        tasks.append(("pi", p, None))
    for p in walk_files(os.path.join(HOME, ".claude", "projects"), ".jsonl"):
        tasks.append(("claude", p, "claude-code"))
    for p in walk_files(os.path.join(HOME, ".claude-opencode", "projects"), ".jsonl"):
        tasks.append(("claude", p, "claude-opencode"))
    for root in (os.path.join(HOME, ".codex", "archive", "sessions"), os.path.join(HOME, ".codex", "sessions")):
        for p in walk_files(root, ".jsonl"):
            tasks.append(("codex", p, None))
    for p in walk_files(os.path.join(HOME, ".local", "share", "opencode", "archive", "projects"), ".json"):
        tasks.append(("opencode-archive", p, None))

    new_cache = {}
    records = []
    changed = False
    total = len(tasks)
    for i, (kind, path, extra) in enumerate(tasks):
        try:
            st = os.stat(path)
            key = path
        except Exception:
            continue
        c = cache.get(key)
        if c and c.get("size") == st.st_size and c.get("mtime") == int(st.st_mtime_ns) and c.get("kind") == kind:
            recs = c.get("records", [])
            new_cache[key] = c
        else:
            if kind == "pi":
                _, recs = parse_pi_file(path)
            elif kind == "claude":
                _, recs = parse_claude_file(path, extra)
            elif kind == "codex":
                _, recs = parse_codex_file(path)
            elif kind == "opencode-archive":
                _, recs = parse_opencode_archive_file(path)
            else:
                recs = []
            new_cache[key] = {"kind": kind, "size": st.st_size, "mtime": int(st.st_mtime_ns), "records": recs}
            changed = True
        records.extend(recs)
        if progress and (i % 200 == 0 or i == total - 1):
            progress(i + 1, total)

    collect_opencode_db(records)
    collect_extra(records)

    deduped = []
    seen = set()
    for r in records:
        ts, key, prov, model, cost, inp, out, cr, cw, sid, msgs = r
        if key:
            if key.startswith(("claude:", "opencode:")):
                h = (key,)
            else:
                h = (key, int(ts), inp + out + cr + cw)
            if h in seen:
                continue
            seen.add(h)
        deduped.append(r)

    deduped = dedupe_bridged_claude(deduped)

    if changed or set(new_cache) != set(cache):
        try:
            tmp = CACHE_PATH + ".tmp"
            with open(tmp, "w") as fh:
                json.dump({"version": CACHE_VERSION, "files": new_cache}, fh, separators=(",", ":"))
            os.replace(tmp, CACHE_PATH)
        except Exception:
            pass
    return deduped

PERIODS = [
    ("today", "Today"),
    ("week", "This week"),
    ("month", "This month"),
    ("24h", "Last 24h"),
    ("7d", "7d"),
    ("30d", "30d"),
    ("all", "All"),
]
ROLLING_DAYS = {"7d": 7, "30d": 30}
RANGE_NAMES = {"week": "This week", "month": "This month", "7d": "Last 7 days", "30d": "Last 30 days"}


def local_midnight(d):
    return datetime.datetime(d.year, d.month, d.day).timestamp() * 1000


def period_start(period, now=None):
    now = now or datetime.datetime.now()
    if period == "today":
        return local_midnight(now)
    if period == "week":
        monday = now - datetime.timedelta(days=now.weekday())
        return local_midnight(monday)
    if period == "month":
        return local_midnight(datetime.datetime(now.year, now.month, 1))
    if period == "24h":
        return (now - datetime.timedelta(hours=24)).timestamp() * 1000
    if period in ROLLING_DAYS:
        return local_midnight(now - datetime.timedelta(days=ROLLING_DAYS[period] - 1))
    return 0


def fmt_money(v):
    return "$" + format(round(v, 2), ",.2f")


def fmt_tok(v):
    v = float(v)
    if v >= 1e9:
        return f"{v/1e9:.1f}B"
    if v >= 1e6:
        return f"{v/1e6:.1f}M"
    if v >= 1e3:
        return f"{v/1e3:.1f}K"
    return str(int(v))


def build_period(records, period, now=None):
    now = now or datetime.datetime.now()
    start = period_start(period, now)
    end = None
    if period == "today":
        end = start + 86400000
    elif period == "week":
        end = start + 7 * 86400000
    elif period == "month":
        next_month = (now.replace(day=1) + datetime.timedelta(days=32)).replace(day=1)
        end = local_midnight(next_month)
    elif period in ROLLING_DAYS:
        end = local_midnight(now) + 86400000

    totals = {}
    sessions_all = set()
    for r in records:
        ts, key, prov, model, cost, inp, out, cr, cw, sid, msgs = r
        if ts < start or (end is not None and ts >= end):
            continue
        k = (prov, model)
        t = totals.get(k)
        if t is None:
            t = {"cost": 0.0, "in": 0, "out": 0, "cr": 0, "cw": 0, "msgs": 0, "sessions": set(), "sources": set()}
            totals[k] = t
        t["cost"] += cost
        t["in"] += inp
        t["out"] += out
        t["cr"] += cr
        t["cw"] += cw
        t["msgs"] += msgs
        if sid:
            t["sessions"].add(sid)
            sessions_all.add((prov, sid))

    provs = {}
    for (prov, model), t in totals.items():
        p = provs.setdefault(prov, {"cost": 0.0, "in": 0, "out": 0, "cr": 0, "cw": 0, "msgs": 0, "sessions": set(), "models": {}})
        p["cost"] += t["cost"]
        p["in"] += t["in"]
        p["out"] += t["out"]
        p["cr"] += t["cr"]
        p["cw"] += t["cw"]
        p["msgs"] += t["msgs"]
        p["sessions"] |= t["sessions"]
        p["models"][model] = t
    for p in provs.values():
        p["tokens"] = p["in"] + p["out"] + p["cr"] + p["cw"]

    grand = {
        "cost": sum(p["cost"] for p in provs.values()),
        "in": sum(p["in"] for p in provs.values()),
        "out": sum(p["out"] for p in provs.values()),
        "cr": sum(p["cr"] for p in provs.values()),
        "cw": sum(p["cw"] for p in provs.values()),
        "msgs": sum(p["msgs"] for p in provs.values()),
        "sessions": len(sessions_all),
    }
    grand["tokens"] = grand["in"] + grand["out"] + grand["cr"] + grand["cw"]
    return {"providers": provs, "grand": grand, "totals": totals, "start": start, "end": end}


def iter_rows(agg):
    provs = agg["providers"]
    for prov in sorted(provs, key=lambda p: -provs[p]["cost"]):
        p = provs[prov]
        yield ("provider", prov, None, p)
        for model in sorted(p["models"], key=lambda m: -p["models"][m]["cost"]):
            yield ("model", prov, model, p["models"][model])


def build_series(records, period, now=None):
    now = now or datetime.datetime.now()
    start = period_start(period, now)
    agg = build_period(records, period, now)
    if period in ("today", "24h"):
        nb = max(1, min(24, now.hour + 1)) if period == "today" else 24
        hours = [datetime.datetime.fromtimestamp(start / 1000 + h * 3600) for h in range(nb)]
        labels = [hour.strftime("%H:%M") for hour in hours]
        bucket = lambda ms: int((ms - start) // 3600000)
        if period == "today":
            range_str = f"{labels[0]} – {labels[-1]}"
        else:
            range_str = f"Last 24h: {hours[0]:%b} {hours[0].day} {hours[0]:%H:%M} – {now:%b} {now.day} {now:%H:%M}"
    else:
        if start == 0:
            earliest = min((r[0] for r in records), default=None)
            if earliest is None:
                earliest = local_midnight(now)
            first = datetime.datetime.fromtimestamp(earliest / 1000).replace(hour=0, minute=0, second=0, microsecond=0)
            start = first.timestamp() * 1000
        start_date = datetime.datetime.fromtimestamp(start / 1000).date()
        nb_full = max(1, (now.date() - start_date).days + 1)
        nb = min(7, nb_full) if period == "week" else nb_full

        def bucket(ms):
            return (datetime.datetime.fromtimestamp(ms / 1000).date() - start_date).days
        labels = []
        for i in range(nb):
            d = start_date + datetime.timedelta(days=i)
            labels.append(d.strftime("%b ") + str(d.day))
        a = start_date
        b = start_date + datetime.timedelta(days=nb - 1)
        if a.year != b.year:
            span = f"{a.strftime('%b')} {a.day}, {a.year} – {b.strftime('%b')} {b.day}, {b.year}"
        else:
            span = f"{a.strftime('%b')} {a.day} – {b.strftime('%b')} {b.day}"
        if a == b:
            span = f"{a.strftime('%b')} {a.day}"
        range_str = f"{RANGE_NAMES[period]}: {span}" if period in RANGE_NAMES else span

    buckets = [dict() for _ in range(nb)]
    for r in records:
        ts, key, prov, model, cost, inp, out, cr, cw, sid, msgs = r
        if ts < start:
            continue
        if period != "all" and agg["end"] is not None and ts >= agg["end"]:
            continue
        b = bucket(ts)
        if b < 0 or b >= nb:
            continue
        bd = buckets[b]
        bd[prov] = bd.get(prov, 0.0) + cost

    prov_order = [p for p in sorted(agg["providers"], key=lambda p: -agg["providers"][p]["cost"]) if agg["providers"][p]["cost"] > 0]
    cumulative = []
    running = {p: 0.0 for p in prov_order}
    for bd in buckets:
        for p, c in bd.items():
            running[p] = running.get(p, 0.0) + c
        cumulative.append(dict(running))
    return {"buckets": cumulative, "labels": labels, "providers": prov_order, "range": range_str}

COLS = [("Sessions", 8), ("Messages", 9), ("List price", 11), ("Tokens", 8), ("Input", 8), ("Output", 8), ("Cache", 8)]


def pick_cols(width):
    if width >= 96:
        return list(COLS)
    return list(COLS[:4])


def row_values(m):
    sess = len(m["sessions"]) if isinstance(m["sessions"], set) else m["sessions"]
    return [str(sess), format(int(m["msgs"]), ","), fmt_money(m["cost"]), fmt_tok(m["in"] + m["out"] + m["cr"] + m["cw"]),
            fmt_tok(m["in"]), fmt_tok(m["out"]), fmt_tok(m["cr"] + m["cw"])]


def total_label(agg, width):
    label = f"Total ({len(agg['providers'])} providers)"
    return label if len(label) <= width else "Total"


def render_text(records, period, width=120):
    now = datetime.datetime.now()
    agg = build_period(records, period, now)
    lines = []
    tabs = "  ".join(("[" + label + "]") if key == period else (" " + label + " ") for key, label in PERIODS)
    lines.append("tally  " + tabs)
    lines.append("cost is an estimate at list price, not a bill")
    lines.append("")
    cols = pick_cols(width)
    name_w = max(16, width - sum(w + 1 for _, w in cols) - 2)
    header = "Provider / model".ljust(name_w) + "".join(h.rjust(w + 1) for h, w in cols)
    lines.append(header)
    lines.append("-" * min(width, len(header)))
    for kind, prov, model, m in iter_rows(agg):
        if kind == "provider":
            name = prov
        else:
            name = "  " + model
        vals = row_values(m)
        lines.append(name[:name_w].ljust(name_w) + "".join(v.rjust(w + 1) for v, (_, w) in zip(vals, cols)))
    if not agg["providers"]:
        lines.append("(no usage in this period)")
    lines.append("-" * min(width, len(header)))
    total = total_label(agg, name_w)
    lines.append(total.ljust(name_w) + "".join(v.rjust(w + 1) for v, (_, w) in zip(row_values(agg["grand"]), cols)))
    if PRICER.missing:
        lines.append("")
        lines.append("no price found for: " + ", ".join(sorted(PRICER.missing)) + " (cost shows $0 for those)")
    return "\n".join(lines)


def export_period(agg, period, directory):
    os.makedirs(directory, exist_ok=True)
    csv_path = os.path.join(directory, f"tally-{period}.csv")
    json_path = os.path.join(directory, f"tally-{period}.json")
    rows = []
    for kind, prov, model, m in iter_rows(agg):
        sess = len(m["sessions"]) if isinstance(m["sessions"], set) else m["sessions"]
        rows.append({
            "period": period,
            "row": kind,
            "provider": prov,
            "model": model or "",
            "sessions": sess,
            "messages": int(m["msgs"]),
            "cost_usd": round(m["cost"], 6),
            "tokens": int(m["in"] + m["out"] + m["cr"] + m["cw"]),
            "input": int(m["in"]),
            "output": int(m["out"]),
            "cache_read": int(m["cr"]),
            "cache_write": int(m["cw"]),
        })
    fields = ["period", "row", "provider", "model", "sessions", "messages", "cost_usd", "tokens", "input", "output", "cache_read", "cache_write"]
    with open(csv_path, "w", newline="") as fh:
        w = csv.DictWriter(fh, fieldnames=fields)
        w.writeheader()
        for r in rows:
            w.writerow(r)
    with open(json_path, "w") as fh:
        json.dump({"period": period, "rows": rows, "total": agg["grand"]}, fh, indent=2, default=lambda o: len(o) if isinstance(o, set) else str(o))
    return csv_path, json_path

PALETTE = [
    curses.COLOR_RED,
    curses.COLOR_GREEN,
    curses.COLOR_YELLOW,
    curses.COLOR_BLUE,
    curses.COLOR_MAGENTA,
    curses.COLOR_CYAN,
    *(8 + color for color in range(curses.COLOR_RED, curses.COLOR_WHITE)),
]
BRIGHT_BLACK = 8
CTRL_O = ord("o") & 0x1F
BRAILLE_BITS = (
    (0x01, 0x08),
    (0x02, 0x10),
    (0x04, 0x20),
    (0x40, 0x80),
)


def fmt_axis(v):
    if v <= 0:
        return "$0"
    if v >= 1_000_000:
        return f"${v / 1_000_000:.1f}M"
    if v >= 100_000:
        return f"${v / 1000:.0f}k"
    whole = abs(v - round(v)) < 1e-9
    if v >= 1000:
        return "${:,.0f}".format(v)
    if v >= 100 or whole:
        return "${:.0f}".format(v)
    if v >= 10:
        return "${:.1f}".format(v)
    return "${:.2f}".format(v)


def nice_step(raw):
    if raw <= 0:
        return 1.0
    exp = math.floor(math.log10(raw))
    base = raw / (10 ** exp)
    mult = min((1, 2, 2.5, 5, 10), key=lambda m: abs(math.log(m / base)))
    return mult * (10 ** exp)


def chart_ticks(ymax, chart_top, chart_bottom):
    chart_h = chart_bottom - chart_top + 1
    target = 2 if chart_h <= 6 else 3 if chart_h <= 10 else 4
    step = nice_step(ymax / target)
    vals = [0.0]
    v = step
    guard = 0
    while v < ymax - 1e-9 and guard < 48:
        vals.append(v)
        v += step
        guard += 1
    vals.append(ymax)
    byrow = {}
    for v in vals:
        row = chart_bottom - int(round(v / ymax * (chart_h - 1)))
        row = max(chart_top, min(chart_bottom, row))
        if row not in byrow or v > byrow[row]:
            byrow[row] = v
    accepted = [(chart_top, ymax), (chart_bottom, 0.0)]
    for row in sorted(byrow):
        if row <= chart_top + 1 or row >= chart_bottom - 1:
            continue
        if all(abs(row - r) >= 2 for r, _ in accepted):
            accepted.append((row, byrow[row]))
    accepted.sort()
    return accepted


def chart_series(series, limit=7):
    provs = list(series["providers"])
    top = provs[:limit]
    rest = provs[limit:]
    out = []
    for bd in series["buckets"]:
        d = {p: bd.get(p, 0.0) for p in top}
        if rest:
            d["other"] = sum(bd.get(p, 0.0) for p in rest)
        out.append(d)
    names = list(top)
    if rest:
        names.append("other")
    return names, out, len(rest)


def legend_layout(names, rest_count, width):
    rows = []
    cur = []
    x = 1
    for p in names:
        lab = f"other ({rest_count})" if p == "other" and rest_count else ("other" if p == "other" else p)
        need = 2 + len(lab)
        if cur and x + need > width - 1:
            rows.append(cur)
            cur = []
            x = 1
        cur.append((p, lab))
        x += need + 2
    if cur:
        rows.append(cur)
    return rows


def render_braille(names, buckets, chart_h, plot_w, ymax):
    masks = [[0] * plot_w for _ in range(chart_h)]
    owners = [[None] * plot_w for _ in range(chart_h)]
    pix_h = chart_h * 4
    pix_w = plot_w * 2
    nb = len(buckets)

    def put(canvas, x, y):
        if 0 <= x < pix_w and 0 <= y < pix_h:
            cx, cy = x // 2, y // 4
            canvas[cy][cx] |= BRAILLE_BITS[y % 4][x % 2]

    def line(canvas, x0, y0, x1, y1):
        dx = abs(x1 - x0)
        sx = 1 if x0 < x1 else -1
        dy = -abs(y1 - y0)
        sy = 1 if y0 < y1 else -1
        err = dx + dy
        while True:
            put(canvas, x0, y0)
            if x0 == x1 and y0 == y1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                x0 += sx
            if e2 <= dx:
                err += dx
                y0 += sy

    for p in reversed(names):
        vals = [(bd.get(p, 0.0) if bd else 0.0) for bd in buckets]
        if not any(v > 0 for v in vals):
            continue
        canvas = [[0] * plot_w for _ in range(chart_h)]
        pts = []
        for i, v in enumerate(vals):
            x = pix_w - 1 if nb <= 1 else int(round(i * (pix_w - 1) / (nb - 1)))
            y = int(round((1.0 - min(v, ymax) / ymax) * (pix_h - 1)))
            pts.append((x, y))
        if vals[0] > 0:
            put(canvas, pts[0][0], pts[0][1])
        for i in range(1, len(pts)):
            if vals[i] <= 0:
                continue
            line(canvas, pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1])
        for cy in range(chart_h):
            for cx in range(plot_w):
                m = canvas[cy][cx]
                if m:
                    masks[cy][cx] |= m
                    owners[cy][cx] = p
    return masks, owners


def x_label_positions(labels, nb, x0, plot_w):
    if not labels:
        return []
    if nb <= 1 or len(labels) <= 1:
        return [(x0, labels[0])]
    max_labels = max(2, min(6, plot_w // 14 + 1))
    idxs = []
    for k in range(max_labels):
        idx = int(round(k * (nb - 1) / (max_labels - 1)))
        if idx not in idxs:
            idxs.append(idx)
    first = labels[idxs[0]]
    last = labels[idxs[-1]]
    last_x = x0 + plot_w - len(last)
    if last_x <= x0 + len(first) + 2:
        return [(x0, first)]
    placed = [(x0, first)]
    for idx in idxs[1:-1]:
        lab = labels[idx]
        cx = x0 + int(round(idx * (plot_w - 1) / (nb - 1)))
        x = max(x0, min(x0 + plot_w - len(lab), cx - len(lab) // 2))
        prev_x, prev_lab = placed[-1]
        if x >= prev_x + len(prev_lab) + 2 and x + len(lab) <= last_x - 2:
            placed.append((x, lab))
    placed.append((last_x, last))
    return placed


def run_tui(records, start_period="all"):
    state = {
        "period": start_period,
        "scroll": 0,
        "status": "",
        "records": records,
        "built": {},
        "colors": {},
        "hidden": set(),
        "provider_lines": {},
        "selected": None,
        "followed": None,
    }

    def rebuild():
        now = datetime.datetime.now()
        state["built"] = {}
        for p, _ in PERIODS:
            agg = build_period(state["records"], p, now)
            series = build_series(state["records"], p, now)
            state["built"][p] = (agg, series)
        state["colors"] = {}
        allp = state["built"]["all"][0]["providers"]
        for idx, prov in enumerate(sorted(allp, key=lambda x: -allp[x]["cost"])):
            state["colors"][prov] = idx

    rebuild()

    def draw(stdscr):
        curses.curs_set(0)
        colors_ok = False
        slots = 1
        if curses.has_colors():
            try:
                curses.start_color()
                curses.use_default_colors()
                palette = [color for color in PALETTE if color < curses.COLORS]
                slots = len(palette)
                for pair, color in enumerate(palette, 1):
                    curses.init_pair(pair, color, -1)
                muted = BRIGHT_BLACK if BRIGHT_BLACK < curses.COLORS else -1
                curses.init_pair(30, curses.COLOR_CYAN, -1)
                curses.init_pair(31, -1, -1)
                curses.init_pair(32, -1, -1)
                curses.init_pair(33, muted, -1)
                curses.init_pair(9, -1, -1)
                colors_ok = True
            except Exception:
                colors_ok = False
                slots = 1
        stdscr.keypad(True)
        stdscr.timeout(-1)
        curses.mousemask(curses.BUTTON1_PRESSED | curses.BUTTON4_PRESSED | curses.BUTTON5_PRESSED)
        curses.mouseinterval(0)

        def cp(n, attr=0):
            if colors_ok:
                try:
                    return curses.color_pair(n) | attr
                except Exception:
                    return attr
            return attr

        def p_attr(p):
            if not colors_ok:
                return curses.A_BOLD if p == "other" else 0
            if p == "other":
                return cp(33)
            return cp(1 + state["colors"].get(p, 0) % slots)

        while True:
            h, w = stdscr.getmaxyx()
            stdscr.erase()
            period = state["period"]
            agg, series = state["built"][period]

            try:
                stdscr.addnstr(0, 1, "tally", max(0, w - 2), cp(30, curses.A_BOLD))
            except curses.error:
                pass
            x = 8
            full_width = x + sum(len(label) + 3 for _, label in PERIODS)
            for key, label in PERIODS:
                if w < full_width:
                    label = label.removeprefix("This ").removeprefix("Last ")
                t = (" " + label + " ")
                attr = cp(30, curses.A_REVERSE | curses.A_BOLD) if key == period else cp(31, curses.A_DIM)
                try:
                    stdscr.addnstr(0, x, t, max(0, w - x - 1), attr)
                except curses.error:
                    pass
                x += len(t) + 1

            labels = series["labels"]
            buckets = series["buckets"]
            nb = len(buckets)
            chart_names, chart_buckets, rest_count = chart_series(series)
            lrows = legend_layout(chart_names, rest_count, w)
            chart_top = 3
            chart_h = max(5, min(16, h // 2 - 2, h - 12 - len(lrows)))
            chart_bottom = chart_top + chart_h - 1

            try:
                title = "Cumulative cost (list price)"
                stdscr.addnstr(2, 1, title, max(0, w - 2), cp(30, curses.A_BOLD))
                stdscr.addnstr(2, 2 + len(title), "· by provider", max(0, w - 3 - len(title)), cp(31, curses.A_DIM))
            except curses.error:
                pass
            rng = series.get("range", "")
            if rng and w >= 34 + len(rng):
                try:
                    stdscr.addnstr(2, w - 1 - len(rng), rng, len(rng), cp(31, curses.A_DIM))
                except curses.error:
                    pass

            ymax = max((sum(b.values()) for b in chart_buckets), default=0.0)
            if nb and ymax > 0:
                ticks = chart_ticks(ymax, chart_top, chart_bottom)
                tick_map = {r: v for r, v in ticks}
                maxlab = max(len(fmt_axis(v)) for _, v in ticks)
                plot_x0 = max(6, maxlab + 2)
                plot_w = max(10, w - plot_x0 - 2)
                for row in range(chart_top, chart_bottom + 1):
                    lab = fmt_axis(tick_map[row]).rjust(plot_x0 - 2) if row in tick_map else " " * (plot_x0 - 2)
                    try:
                        stdscr.addnstr(row, 0, lab, plot_x0 - 2, cp(31, curses.A_DIM))
                    except curses.error:
                        pass
                    ax = "└" if row == chart_bottom else ("┤" if row in tick_map else "│")
                    try:
                        stdscr.addnstr(row, plot_x0 - 1, ax, 1, cp(31, curses.A_DIM))
                    except curses.error:
                        pass
                    if row in tick_map:
                        ch = "─" if row == chart_bottom else "┈"
                        try:
                            stdscr.addnstr(row, plot_x0, ch * plot_w, plot_w, cp(32, curses.A_DIM))
                        except curses.error:
                            pass
                masks, owners = render_braille(chart_names, chart_buckets, chart_h, plot_w, ymax)
                for row in range(chart_h):
                    for col in range(plot_w):
                        m = masks[row][col]
                        if not m:
                            continue
                        owner = owners[row][col]
                        ch = chr(0x2800 + m)
                        try:
                            stdscr.addnstr(chart_top + row, plot_x0 + col, ch, 1, p_attr(owner))
                        except curses.error:
                            pass
                for lx, lab in x_label_positions(labels, nb, plot_x0, plot_w):
                    try:
                        stdscr.addnstr(chart_bottom + 1, lx, lab, len(lab), cp(31, curses.A_DIM))
                    except curses.error:
                        pass
            else:
                plot_x0 = 8
                try:
                    stdscr.addnstr(chart_top + chart_h // 2, plot_x0, "No usage in this period", max(0, w - plot_x0 - 2), cp(31, curses.A_DIM))
                except curses.error:
                    pass

            legend_y = chart_bottom + 2
            for ri, rowitems in enumerate(lrows):
                lx = 1
                for p, lab in rowitems:
                    try:
                        stdscr.addnstr(legend_y + ri, lx, "●", 1, p_attr(p) | curses.A_BOLD)
                        stdscr.addnstr(legend_y + ri, lx + 2, lab, len(lab), cp(9))
                    except curses.error:
                        pass
                    lx += len(lab) + 4
            table_y = legend_y + (len(lrows) + 1 if lrows else 1)

            cols = pick_cols(w)
            name_w = max(16, min(48, w - sum(cw + 1 for _, cw in cols) - 2))
            header = "  " + "Provider / model".ljust(name_w - 2) + "".join(h.rjust(cw + 1) for h, cw in cols)
            try:
                stdscr.addnstr(table_y, 1, header[: max(0, w - 2)], w - 2, cp(9, curses.A_BOLD))
                stdscr.addnstr(table_y + 1, 1, "─" * min(len(header), w - 2), w - 2, cp(31, curses.A_DIM))
            except curses.error:
                pass
            rows = [row for row in iter_rows(agg) if row[0] == "provider" or row[1] not in state["hidden"]]
            state["provider_lines"] = {}
            view_top = table_y + 2
            visible = max(1, h - 3 - view_top)
            providers = [row[1] for row in rows if row[0] == "provider"]
            if providers and state["selected"] not in (None, *providers):
                state["selected"] = providers[0]
            selected = state["selected"]
            following = (period, selected, selected in state["hidden"])
            if selected in providers and state["followed"] != following:
                first = next(index for index, row in enumerate(rows) if row[1] == selected)
                end = first + sum(row[1] == selected for row in rows)
                state["scroll"] = min(first, max(state["scroll"], end - visible))
            state["followed"] = following
            state["scroll"] = max(0, min(state["scroll"], max(0, len(rows) - visible)))
            for i in range(visible):
                ri = state["scroll"] + i
                if ri >= len(rows):
                    break
                kind, prov, model, m = rows[ri]
                vals = row_values(m)
                values = "".join(v.rjust(cw + 1) for v, (_, cw) in zip(vals, cols))
                if kind == "provider":
                    state["provider_lines"][view_top + i] = (prov, name_w)
                    try:
                        stdscr.addnstr(view_top + i, 1, "●", 1, p_attr(prov) | curses.A_BOLD)
                    except curses.error:
                        pass
                    label = f"{prov} (+{len(m['models'])})" if prov in state["hidden"] else prov
                    name_str = (" " + label)[: max(0, name_w - 2)].ljust(max(0, name_w - 2))
                    attr = cp(9, curses.A_BOLD)
                    if prov == selected:
                        try:
                            stdscr.addnstr(view_top + i, 2, "›", 1, cp(9, curses.A_BOLD))
                        except curses.error:
                            pass
                else:
                    name_str = (" " + model)[: max(0, name_w - 2)].ljust(max(0, name_w - 2))
                    attr = cp(9)
                try:
                    stdscr.addnstr(view_top + i, 3, name_str, max(0, w - 4), attr)
                except curses.error:
                    pass
                try:
                    stdscr.addnstr(view_top + i, 1 + name_w, values, max(0, w - 2 - name_w), attr)
                except curses.error:
                    pass
            if not rows:
                try:
                    stdscr.addnstr(view_top, 1, "(no usage in this period)", max(0, w - 2), cp(31, curses.A_DIM))
                except curses.error:
                    pass

            total_y = view_top + max(1, min(len(rows), visible))
            total = total_label(agg, name_w - 2).ljust(name_w - 2)
            total += "".join(v.rjust(cw + 1) for v, (_, cw) in zip(row_values(agg["grand"]), cols))
            try:
                stdscr.addnstr(total_y, 1, "─" * min(len(header), w - 2), w - 2, cp(31, curses.A_DIM))
                stdscr.addnstr(total_y + 1, 3, total, max(0, w - 4), cp(9, curses.A_BOLD))
            except curses.error:
                pass

            foot = "↑↓ select  ←→/enter/click models  ctrl+o all  1-7/tab period  e export  r refresh  q quit"
            if PRICER.missing:
                foot = "unpriced: " + ",".join(sorted(PRICER.missing))[:40] + "   " + foot
            try:
                if state["status"]:
                    stdscr.addnstr(h - 1, 1, state["status"][: max(0, w - 2)], w - 2, cp(9))
                else:
                    stdscr.addnstr(h - 1, 1, foot[: max(0, w - 2)], w - 2, cp(31, curses.A_DIM))
            except curses.error:
                pass
            stdscr.refresh()

            ch = stdscr.getch()
            if ch in (ord("q"), ord("Q"), 27):
                return
            elif ord("1") <= ch < ord("1") + len(PERIODS):
                state["period"] = PERIODS[ch - ord("1")][0]
                state["scroll"] = 0
                state["status"] = ""
            elif ch in (ord("\t"), ord("]")):
                keys = [p for p, _ in PERIODS]
                idx = keys.index(state["period"])
                state["period"] = keys[(idx + 1) % len(keys)]
                state["scroll"] = 0
                state["status"] = ""
            elif ch in (ord("["), curses.KEY_BTAB):
                keys = [p for p, _ in PERIODS]
                idx = keys.index(state["period"])
                state["period"] = keys[(idx - 1) % len(keys)]
                state["scroll"] = 0
                state["status"] = ""
            elif ch in (curses.KEY_UP, curses.KEY_DOWN) and providers:
                step = 1 if ch == curses.KEY_DOWN else -1
                stops = [None, *providers]
                state["selected"] = stops[(stops.index(selected) + step) % len(stops)]
            elif ch == curses.KEY_LEFT and selected in providers:
                state["hidden"].add(selected)
            elif ch == curses.KEY_RIGHT and selected in providers:
                state["hidden"].discard(selected)
            elif ch in (ord("\n"), ord("\r"), curses.KEY_ENTER) and selected in providers:
                state["hidden"] ^= {selected}
            elif ch == ord("j"):
                state["scroll"] += 1
            elif ch == ord("k"):
                state["scroll"] = max(0, state["scroll"] - 1)
            elif ch == curses.KEY_NPAGE:
                state["scroll"] += 10
            elif ch == curses.KEY_PPAGE:
                state["scroll"] = max(0, state["scroll"] - 10)
            elif ch in (ord("g"), curses.KEY_HOME):
                state["scroll"] = 0
            elif ch in (ord("G"), curses.KEY_END):
                state["scroll"] = 10 ** 6
            elif ch == CTRL_O:
                shown = set(agg["providers"])
                if state["hidden"] & shown:
                    state["hidden"] -= shown
                else:
                    state["hidden"] |= shown
            elif ch == curses.KEY_MOUSE:
                try:
                    _, column, line, _, buttons = curses.getmouse()
                except curses.error:
                    continue
                if buttons & curses.BUTTON4_PRESSED:
                    state["scroll"] = max(0, state["scroll"] - 3)
                elif buttons & curses.BUTTON5_PRESSED:
                    state["scroll"] += 3
                elif buttons & curses.BUTTON1_PRESSED and line in state["provider_lines"]:
                    provider, name_width = state["provider_lines"][line]
                    if 1 <= column <= name_width:
                        state["selected"] = provider
                        state["hidden"] ^= {provider}
            elif ch == ord("e"):
                outdir = os.path.join(CACHE_DIR, "export")
                paths = []
                for p, _ in PERIODS:
                    agg_p, _s = state["built"][p]
                    cpath, _ = export_period(agg_p, p, outdir)
                    paths.append(cpath)
                state["status"] = "exported CSV + JSON to " + outdir
            elif ch == ord("r"):
                state["status"] = "refreshing…"
                try:
                    stdscr.addnstr(h - 1, 1, state["status"].ljust(w - 2), max(0, w - 2), cp(9))
                    stdscr.refresh()
                except curses.error:
                    pass
                try:
                    state["records"] = collect_all()
                except Exception as e:
                    state["status"] = f"refresh failed: {e}"
                rebuild()
                state["status"] = "refreshed"

    try:
        curses.wrapper(draw)
    except KeyboardInterrupt:
        pass


def main():
    ap = argparse.ArgumentParser(description="Combined token and cost usage across local coding agents.")
    ap.add_argument("--period", choices=[key for key, _ in PERIODS], default="all",
                    help="period for --text/--json/--export and initial TUI tab")
    ap.add_argument("--text", action="store_true", help="print a plain table and exit")
    ap.add_argument("--json", action="store_true", help="print JSON for the selected period and exit")
    ap.add_argument("--export", metavar="DIR", help="write CSV and JSON for the selected period to DIR and exit")
    ap.add_argument("--no-cache", action="store_true", help="ignore the per-file parse cache")
    ap.add_argument("--width", type=int, default=120, help="width for --text output")
    args = ap.parse_args()

    non_tty = not sys.stdout.isatty()
    if args.text or args.json or args.export or non_tty:
        sys.stderr.write("reading usage data…\n")
        records = collect_all(use_cache=not args.no_cache)
        now = datetime.datetime.now()
        if args.json:
            agg = build_period(records, args.period, now)
            rows = []
            for kind, prov, model, m in iter_rows(agg):
                rows.append({
                    "row": kind, "provider": prov, "model": model or "",
                    "sessions": len(m["sessions"]) if isinstance(m["sessions"], set) else m["sessions"],
                    "messages": m["msgs"], "cost_usd": round(m["cost"], 6),
                    "tokens": m["in"] + m["out"] + m["cr"] + m["cw"],
                    "input": m["in"], "output": m["out"],
                    "cache_read": m["cr"], "cache_write": m["cw"],
                })
            print(json.dumps({"period": args.period, "rows": rows, "total": agg["grand"], "priced_missing": sorted(PRICER.missing)}, indent=2))
        elif args.export:
            agg = build_period(records, args.period, now)
            cpath, jpath = export_period(agg, args.period, args.export)
            print(cpath)
            print(jpath)
        else:
            print(render_text(records, args.period, args.width))
        return

    sys.stderr.write("reading usage data…\n")
    records = collect_all()
    sys.stderr.write("\r\033[K")
    run_tui(records, args.period)

if __name__ == "__main__":
    main()
