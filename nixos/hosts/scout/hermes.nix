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

      plugins.enabled = [ "hermes-mobile-app-connector" ];

      stt.provider = "groq";
      voice.greeting = false;

      webapp = {
        enabled = true;
        public_url = "https://${domainName}";
      };
    };
  };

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
}
