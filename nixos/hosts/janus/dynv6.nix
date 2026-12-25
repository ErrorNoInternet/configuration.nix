{
  config,
  pkgs,
  self,
  ...
}:
{
  age.secrets.dynv6.file = "${self}/agenix/dynv6.age";

  systemd.services.dynv6 = {
    startAt = "hourly";

    serviceConfig = {
      EnvironmentFile = config.age.secrets.dynv6.path;
      Type = "oneshot";
    };

    path = [ pkgs.curl ];

    script = ''
      curl -4fsSL "https://ipv4.dynv6.com/api/update?ipv4=auto&token=$TOKEN&zone=errornointernet.dynv6.net"
    '';
  };
}
