{ pkgs, ... }:
let
  home = "/var/lib/subsidy-index";

  deploy = pkgs.writeShellApplication {
    name = "deploy-subsidy-index";
    runtimeInputs = with pkgs; [
      coreutils
      findutils
      git
    ];
    text = ''
      cd ${home}
      source=$(mktemp -d)
      release=$(mktemp -d release-XXXXXX)
      trap 'rm -rf "$source"' EXIT
      trap 'rm -rf "$release"' ERR

      git clone --quiet --depth 1 https://github.com/ErrorNoInternet/subsidy-index "$source"
      cp -r "$source"/{index.html,favicon.svg,preview.png,css,js,vendor,data} "$release"
      chmod -R u=rwX,go=rX "$release"

      ln -sfn "$release" next
      mv -T next current
      find . -mindepth 1 -maxdepth 1 -type d ! -name "$release" -exec rm -rf {} +
      echo "deployed $(git -C "$source" log -1 --format='%h %s')"
    '';
  };
in
{
  environment = {
    persistence."/persist".directories = [ home ];
    systemPackages = [ deploy ];
  };

  services.nginx.virtualHosts."subsidies.error.tuxcord.net" = {
    acmeRoot = null;
    onlySSL = true;
    useACMEHost = "errornointernet.tuxcord.net";

    root = "${home}/current";
    extraConfig = ''
      add_header Cache-Control no-cache;
      gzip on;
      gzip_types application/json image/svg+xml text/css text/javascript;
    '';
  };

  systemd.services.nginx.unitConfig.RequiresMountsFor = home;
}
