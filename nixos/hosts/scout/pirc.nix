{ pkgs, self', ... }:
let
  version = "0.7.0";

  relaySrc = pkgs.fetchurl {
    url = "https://github.com/pirc-dev/pirc/releases/download/v${version}/pirc-relay-${version}-linux-amd64.tar.gz";
    hash = "sha256-pF+NdIBuppDecHjWyihBrEUaOL76frJwvWsvHpXfHCs=";
  };

  webSrc = pkgs.fetchurl {
    url = "https://github.com/pirc-dev/pirc/releases/download/v${version}/pirc-web-${version}.tar.gz";
    hash = "sha256-iZI8ZNsnZmhzULIJN7IOTluW0gtB6IPlxtDjegA8YSg=";
  };

  relay = pkgs.runCommand "pirc-relay-${version}" { } ''
    mkdir -p $out
    tar -xzf ${relaySrc} --strip-components=1 -C $out
  '';

  web = pkgs.runCommand "pirc-web-${version}" { } ''
    mkdir -p $out
    tar -xzf ${webSrc} --strip-components=1 -C $out
  '';

  gateway = "${self'.packages.pirc-gateway}/bin/pirc-gateway";
in
{
  environment = {
    persistence."/persist".directories = [
      {
        directory = "/var/lib/pirc-gateway";
        user = "pirc-gateway";
        group = "pirc-gateway";
        mode = "0700";
      }
      {
        directory = "/var/lib/pirc-relay";
        user = "pirc-relay";
        group = "pirc-relay";
        mode = "0700";
      }
      {
        directory = "/var/lib/pirc-web";
        user = "pirc-web";
        group = "pirc-web";
        mode = "0700";
      }
    ];

    systemPackages = [
      (pkgs.writeShellScriptBin "pirc-relay" ''
        export PIRC_RELAY_DATA_DIR=/var/lib/pirc-relay
        export PIRC_RELAY_URL=wss://pirc.error.tuxcord.net
        exec ${relay}/pirc-relay "$@"
      '')
      (pkgs.writeShellScriptBin "pirc-web" ''
        export PIRC_WEB_DIR=/var/lib/pirc-web
        export PIRC_WEB_PAGE=${web}/page
        export PIRC_WEB_ORIGIN=https://pirc.error.tuxcord.net
        export PIRC_WEB_LISTEN=127.0.0.1:7402
        export PIRC_WEB_PLAINTEXT=true
        export PIRC_WEB_TRUSTED_PROXIES=127.0.0.1
        exec ${pkgs.nodejs_24}/bin/node ${web}/pirc-web.mjs "$@"
      '')
    ];
  };

  users = {
    groups = {
      pirc-gateway = { };
      pirc-relay = { };
      pirc-web = { };
    };

    users = {
      pirc-gateway = {
        isSystemUser = true;
        group = "pirc-gateway";
        home = "/var/lib/pirc-gateway";
      };

      pirc-relay = {
        isSystemUser = true;
        group = "pirc-relay";
        home = "/var/lib/pirc-relay";
      };

      pirc-web = {
        isSystemUser = true;
        group = "pirc-web";
        home = "/var/lib/pirc-web";
      };
    };
  };

  systemd.services = {
    pirc-gateway = {
      description = "PiRC push gateway";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      environment = {
        PIRC_GATEWAY_KEY_FILE = "/var/lib/pirc-gateway/key";
        PIRC_GATEWAY_LISTEN = "127.0.0.1:8444";
        PIRC_GATEWAY_TRUSTED_PROXIES = "127.0.0.1";
        PIRC_GATEWAY_UNIFIEDPUSH_SERVERS = "https://ntfy.sh";
      };

      preStart = ''
        test -s "$PIRC_GATEWAY_KEY_FILE" || ${gateway} genkey > "$PIRC_GATEWAY_KEY_FILE"
      '';

      serviceConfig = {
        Type = "simple";
        User = "pirc-gateway";
        Group = "pirc-gateway";
        ExecStart = "${gateway} serve";
        Restart = "on-failure";
        RestartSec = 5;
        StateDirectory = "pirc-gateway";
        StateDirectoryMode = "0700";

        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" ];
        UMask = "0077";
      };
    };

    pirc-relay = {
      description = "PiRC relay";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [ "network-online.target" ];

      environment = {
        PIRC_RELAY_DATA_DIR = "/var/lib/pirc-relay";
        PIRC_RELAY_LISTEN = "127.0.0.1:8443";
        PIRC_RELAY_PLAINTEXT = "true";
        PIRC_RELAY_TRUSTED_PROXIES = "127.0.0.1";
        PIRC_RELAY_PUSH_GATEWAY = "http://127.0.0.1:8444";
        PIRC_RELAY_URL = "wss://pirc.error.tuxcord.net";
      };

      serviceConfig = {
        Type = "simple";
        User = "pirc-relay";
        Group = "pirc-relay";
        ExecStart = "${relay}/pirc-relay serve";
        Restart = "on-failure";
        RestartSec = 5;
        StateDirectory = "pirc-relay";
        StateDirectoryMode = "0700";

        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        MemoryDenyWriteExecute = true;
        SystemCallArchitectures = "native";
        SystemCallFilter = [ "@system-service" ];
        UMask = "0077";
      };
    };

    pirc-web = {
      description = "PiRC web app";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [
        "network-online.target"
        "pirc-relay.service"
      ];

      environment = {
        PIRC_WEB_DIR = "/var/lib/pirc-web";
        PIRC_WEB_PAGE = "${web}/page";
        PIRC_WEB_ORIGIN = "https://pirc.error.tuxcord.net";
        PIRC_WEB_LISTEN = "127.0.0.1:7402";
        PIRC_WEB_PLAINTEXT = "true";
        PIRC_WEB_TRUSTED_PROXIES = "127.0.0.1";
      };

      serviceConfig = {
        Type = "simple";
        User = "pirc-web";
        Group = "pirc-web";
        ExecStart = "${pkgs.nodejs_24}/bin/node ${web}/pirc-web.mjs serve";
        Restart = "on-failure";
        RestartSec = 5;
        StateDirectory = "pirc-web";
        StateDirectoryMode = "0700";

        NoNewPrivileges = true;
        CapabilityBoundingSet = "";
        ProtectSystem = "strict";
        ProtectHome = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectKernelTunables = true;
        ProtectKernelModules = true;
        ProtectKernelLogs = true;
        ProtectControlGroups = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectProc = "invisible";
        RestrictAddressFamilies = [
          "AF_INET"
          "AF_INET6"
          "AF_UNIX"
        ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        SystemCallArchitectures = "native";
        UMask = "0077";
      };
    };
  };

  services.nginx.virtualHosts."pirc.error.tuxcord.net" = {
    acmeRoot = null;
    onlySSL = true;
    useACMEHost = "errornointernet.tuxcord.net";

    locations = {
      "/v1alpha1" = {
        proxyPass = "http://127.0.0.1:8443";
        proxyWebsockets = true;
      };

      "/push/".proxyPass = "http://127.0.0.1:8444/";

      "/" = {
        proxyPass = "http://127.0.0.1:7402";
        extraConfig = ''
          proxy_buffering off;
          proxy_read_timeout 1h;
        '';
      };
    };
  };
}
