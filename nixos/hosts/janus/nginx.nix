let
  ports = {
    share = 1010;
    netchat = 1015;
  };
in
{
  networking.firewall.allowedTCPPorts = builtins.attrValues ports;

  services.nginx = {
    enable = true;

    clientMaxBodySize = "10G";
    recommendedGzipSettings = true;
    recommendedTlsSettings = true;

    virtualHosts =
      let
        mkHost = port: {
          serverName = "janus.error.tuxcord.net";

          onlySSL = true;

          listen =
            map
              (addr: {
                inherit addr port;
                ssl = true;
              })
              [
                "0.0.0.0"
                "[::]"
              ];

          extraConfig = ''
            error_page 497 =307 https://$host:$server_port$request_uri;
          '';
        };
      in
      {
        netchat = mkHost ports.netchat // {
          locations."/" = {
            proxyPass = "http://127.0.0.1:11015/";
            extraConfig = ''
              proxy_set_header Host $host:$server_port;
              proxy_set_header X-Real-IP $remote_addr;
              proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
              proxy_set_header X-Forwarded-Proto $scheme;
            '';
          };
        };

        share = mkHost ports.share // {
          root = "/srv/share";
          locations."/".extraConfig = ''
            disable_symlinks on from=$document_root;
          '';
        };
      };
  };
}
