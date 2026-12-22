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

  python = map (name: pkgs.writeShellScriptBin name ''exec ${package.hermesVenv}/bin/python "$@"'') [
    "python"
    "python3"
  ];

  mobileConnector = pkgs.runCommand "hermes-mobile-app-connector" { } ''
    cp -r ${self.pins.hermes-official-plugins}/hermes-mobile-app-connector $out
  '';
in
{
  imports = [ inputs.hermes-agent.nixosModules.default ];

  age.secrets.hermes.file = "${self}/agenix/hermes.age";

  services.hermes-agent = {
    enable = true;
    addToSystemPackages = true;

    inherit package;
    stateDir = "/persist/var/lib/hermes";
    environmentFiles = [ config.age.secrets.hermes.path ];
    extraPackages =
      python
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

      browser.executable_path = lib.getExe pkgs.chromium;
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

      voice.greeting = false;

      webapp = {
        enabled = true;
        public_url = "https://${domainName}";
      };
    };
  };

  fonts.packages = with pkgs; [
    dejavu_fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
  ];

  services.nginx.virtualHosts.${domainName} = {
    acmeRoot = null;
    onlySSL = true;
    useACMEHost = "errornointernet.tuxcord.net";

    locations."/" = {
      proxyPass = "http://127.0.0.1:9120";
      proxyWebsockets = true;
    };
  };

  systemd.services.hermes-agent.serviceConfig = {
    CPUWeight = 50;
    InaccessiblePaths = [
      "/persist/var/lib/couchdb"
      "/persist/var/lib/freshrss"
      "/srv"
      "/var/lib/couchdb"
      "/var/lib/freshrss"
    ];
    MemoryMax = "2G";
    PrivateDevices = true;
  };

  systemd.slices."user-${toString config.users.users.hermes.uid}".sliceConfig.MemoryMax = "4G";

  users.users.hermes.uid = 988;
}
