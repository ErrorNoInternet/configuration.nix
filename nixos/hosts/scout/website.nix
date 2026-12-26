{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.users.users.website) home;
  listenAddress = "127.0.0.1:80";
  website = pkgs.callPackage "${inputs.website}/package.nix" { };
in
{
  environment.persistence."/persist".directories = [
    {
      directory = home;
      group = "website";
      user = "website";
    }
  ];

  users = {
    groups.website = { };

    users.website = {
      group = "website";
      home = "/var/lib/website";
      isSystemUser = true;
    };
  };

  services.nginx = {
    commonHttpConfig = ''
      limit_conn_zone $binary_remote_addr zone=packets_visitor_connections:1m;
      limit_conn_zone $server_name zone=packets_connections:1m;
      limit_req_zone $binary_remote_addr zone=packets_requests:1m rate=1r/s;
    '';

    virtualHosts."error.tuxcord.net" = {
      acmeRoot = null;
      onlySSL = true;
      useACMEHost = "errornointernet.tuxcord.net";

      root = "${website}/share/website";
      extraConfig = ''
        add_header Cache-Control no-cache;
        gzip on;
        gzip_types text/css text/javascript;
      '';

      locations."= /packets" = {
        proxyPass = "http://${listenAddress}";
        extraConfig = ''
          client_max_body_size 1k;

          limit_conn packets_visitor_connections 10;
          limit_conn packets_connections 200;
          limit_conn_status 429;
          limit_req zone=packets_requests burst=10 nodelay;
          limit_req_status 429;
        '';
      };
    };
  };

  systemd.services.website = {
    after = [ "network.target" ];
    wantedBy = [ "multi-user.target" ];

    serviceConfig = {
      AmbientCapabilities = "CAP_NET_BIND_SERVICE";
      ExecStart = "${lib.getExe website} --listen ${listenAddress} --state ${home}/packets.json";
      Group = "website";
      MemoryMax = "128M";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ReadWritePaths = [ home ];
      Restart = "always";
      User = "website";
    };
  };
}
