{ lib, python3, ... }:
python3.pkgs.buildPythonApplication {
  pname = "tally";
  version = "0.1.0";
  format = "other";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = ./tally.py;
  };

  dontUnpack = true;

  doCheck = true;
  checkPhase = ''
    runHook preCheck
    ${python3.interpreter} - "$src/tally.py" <<'EOF'
import importlib.util, sys
spec = importlib.util.spec_from_file_location("tally", sys.argv[1])
tally = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tally)
keys = [key for key, _ in tally.PERIODS]
assert keys == ["today", "week", "month", "24h", "7d", "30d", "all"], keys
assert any(name == "List price" for name, _ in tally.COLS), tally.COLS
text = tally.render_text([], "today")
assert text.lower().count("list price") == 2
lines = text.split("\n")
totals = [i for i, line in enumerate(lines) if line.startswith("Total")]
header = next(i for i, line in enumerate(lines) if line.startswith("Provider / model"))
assert len(totals) == 1 and totals[0] > header, lines
EOF
    runHook postCheck
  '';

  installPhase = ''
    runHook preInstall
    install -Dm755 "$src/tally.py" "$out/bin/tally"
    runHook postInstall
  '';

  meta = {
    description = "Combined token and cost usage across local coding agents";
    license = lib.licenses.mit;
    mainProgram = "tally";
  };
}
