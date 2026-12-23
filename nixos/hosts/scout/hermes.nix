{
  config,
  inputs,
  inputs',
  lib,
  pkgs,
  self,
  ...
}:
let
  domainName = "hermes.error.tuxcord.net";

  # TODO: https://github.com/NousResearch/hermes-agent/issues/144616
  package = inputs'.hermes-agent.packages.messaging.override {
    version = lib.removePrefix "v" (lib.importJSON "${self}/flake.lock")
    .nodes.hermes-agent.original.ref;
  };

  cuaDriver =
    let
      pin = (lib.importJSON "${inputs.hermes-agent}/pm/lock.json").packages.cua-driver;
    in
    pkgs.stdenv.mkDerivation {
      pname = "cua-driver";
      inherit (pin) version;

      src = pkgs.fetchurl { inherit (pin.artifacts.linux-x64) sha256 url; };
      sourceRoot = ".";

      nativeBuildInputs = [ pkgs.autoPatchelfHook ];

      buildInputs = with pkgs; [
        libx11
        libxi
        libxkbcommon
        libxtst
        stdenv.cc.cc.lib
      ];

      installPhase = ''
        install -Dm755 -t $out/bin cua-cursor-theme cua-driver
      '';

      meta.mainProgram = "cua-driver";
    };

  python = map (name: pkgs.writeShellScriptBin name ''exec ${package.hermesVenv}/bin/python "$@"'') [
    "python"
    "python3"
  ];

  screen = with pkgs; [
    at-spi2-core
    dbus
    papirus-icon-theme
    setxkbmap
    tigervnc
    xauth
    xdpyinfo
    xfce4-panel
    xfce4-settings
    xfce4-terminal
    xfconf
    xfdesktop
    xfwm4
    xprop
    xset
    xsetroot
  ];

  mobileConnector = pkgs.runCommand "hermes-mobile-app-connector" { } ''
    cp -r ${self.pins.hermes-official-plugins}/hermes-mobile-app-connector $out
  '';
in
{
  imports = [ inputs.hermes-agent.nixosModules.default ];

  age.secrets.hermes.file = "${self}/agenix/hermes.age";

  services = {
    hermes-agent = {
      enable = true;
      addToSystemPackages = true;

      inherit package;
      stateDir = "/persist/var/lib/hermes";
      environmentFiles = [ config.age.secrets.hermes.path ];
      extraPackages =
        python
        ++ screen
        ++ (with pkgs; [
          curl
          poppler-utils
          yt-dlp
        ]);
      extraPlugins = [ mobileConnector ];

      settings = {
        model = {
          default = "deepseek-v4.1-flash";
          provider = "opencode-go";
        };

        browser = {
          executable_path = lib.getExe pkgs.chromium;
          headed = true;
        };

        compression.threshold_tokens = 400000;
        cron.wrap_response = false;

        discord = {
          no_thread_channels = [
            "1072403569782833242"
            "1424805403593805856"
            "1424846910149103770"
          ];
          reactions = false;
        };

        display = {
          memory_notifications = "off";
          platforms.discord = {
            long_running_notifications = false;
            tool_progress = "off";
          };
        };

        platforms.discord.home_channel = {
          chat_id = "1568137079160836166";
          name = "errornointernet";
          platform = "discord";
        };

        plugins.enabled = [ "hermes-mobile-app-connector" ];

        stt = {
          echo_transcripts = false;
          provider = "groq";
        };

        tts.provider = "gemini";

        voice = {
          greeting = false;
          voice_chat_mode = "gemini-live";
        };

        webapp = {
          enabled = true;
          public_url = "https://${domainName}";
        };
      };
    };

    nginx.virtualHosts.${domainName} = {
      acmeRoot = null;
      onlySSL = true;
      useACMEHost = "errornointernet.tuxcord.net";

      locations."/" = {
        proxyPass = "http://127.0.0.1:9120";
        proxyWebsockets = true;
      };
    };
  };

  fonts.packages = with pkgs; [
    dejavu_fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];

  systemd = {
    services.hermes-agent = {
      environment = {
        ACCESSIBILITY_ENABLED = "1";
        HERMES_CUA_DRIVER_CMD = lib.getExe cuaDriver;
        XDG_DATA_DIRS = lib.makeSearchPath "share" screen;
      };

      serviceConfig = {
        CPUWeight = 50;
        InaccessiblePaths = [
          "/persist/var/lib/couchdb"
          "/persist/var/lib/freshrss"
          "/srv"
          "/var/lib/couchdb"
          "/var/lib/freshrss"
        ];
        MemoryMax = "4G";
        OOMPolicy = "continue";
        PrivateDevices = true;
      };
    };

    slices."user-${toString config.users.users.hermes.uid}".sliceConfig.MemoryMax = "4G";
  };

  users.users.hermes.uid = 988;
}
