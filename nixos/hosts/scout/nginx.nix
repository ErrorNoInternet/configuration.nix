{ pkgs, ... }:
{
  environment = {
    persistence."/persist".directories = [
      {
        directory = "/etc/nginx";
        group = "nginx";
        user = "nginx";
      }
    ];

    systemPackages = with pkgs; [
      apacheHttpd
      nginx
    ];
  };

  users = {
    groups.webdav = { };

    users.nginx.extraGroups = [
      "acme"
      "webdav"
    ];
  };

  services.nginx = {
    enable = true;
    additionalModules = with pkgs.nginxModules; [ dav ];

    clientMaxBodySize = "256M";
    recommendedProxySettings = true;
    recommendedTlsSettings = true;

    commonHttpConfig = ''
      real_ip_header proxy_protocol;
      set_real_ip_from 10.0.2.15;
    '';

    defaultListen = [
      {
        addr = "0.0.0.0";
        port = 443;
        proxyProtocol = true;
        ssl = true;
      }
    ];

    virtualHosts =
      let
        defaultOptions = {
          acmeRoot = null;
          onlySSL = true;
          useACMEHost = "errornointernet.tuxcord.net";
        };
      in
      {
        "couchdb.error.tuxcord.net" = defaultOptions // {
          locations."/" = {
            proxyPass = "http://localhost:5984";
            extraConfig = ''
              proxy_pass_header Authorization;
            '';
          };
        };

        "freshrss.error.tuxcord.net" = defaultOptions;

        "scout.error.tuxcord.net" = defaultOptions // {
          root = "/var/www/scout";
          locations."/".index = "index.html";
        };

        "webdav.error.tuxcord.net" = defaultOptions // {
          root = "/srv/webdav";

          locations."/" = {
            extraConfig = ''
              client_max_body_size 10G;

              dav_methods PUT DELETE MKCOL COPY MOVE;
              dav_ext_methods PROPFIND OPTIONS;

              create_full_put_path on;
              dav_access user:rw group:rw all:r;

              autoindex on;

              auth_basic "WebDAV";
              auth_basic_user_file /etc/nginx/webdav.htpasswd;
            '';
          };
        };
      };
  };

  systemd = {
    tmpfiles.rules = [
      "d /srv/webdav 0775 nginx webdav -"
    ];

    services.nginx.serviceConfig.ReadWritePaths = [
      "/srv"
    ];
  };
}
