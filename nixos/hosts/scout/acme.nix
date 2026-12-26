{
  config,
  pkgs,
  self,
  ...
}:
let
  domainName = "errornointernet.tuxcord.net";
in
{
  environment.persistence."/persist".directories = [
    {
      directory = "/var/lib/acme";
      group = "acme";
      user = "acme";
    }
  ];

  age.secrets = {
    ddns.file = "${self}/agenix/ddns.age";
    ntfy.file = "${self}/agenix/ntfy.age";
  };

  security.acme = {
    acceptTerms = true;

    defaults = {
      email = "error@tuxcord.net";
      reloadServices = [ "nginx" ];
      postRun = ''
        source ${config.age.secrets.ntfy.path}
        export NTFY_TOPIC=$TOPIC_acme
        ${pkgs.ntfy-sh}/bin/ntfy publish -T recycle -t "${config.host.name}" "HTTPS certificate has been renewed"
      '';
    };

    certs.${domainName} = {
      dnsProvider = "rfc2136";
      dnsResolver = "1.1.1.1:53";
      environmentFile = config.age.secrets.ddns.path;
      extraDomainNames = [
        "*.${domainName}"
        "*.error.tuxcord.net"
        "error.tuxcord.net"
        "errornointernet.dynv6.net"
      ];
    };
  };

  programs.ssh.knownHosts."janus.error.tuxcord.net".publicKey =
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIEg4Hmzo5GJjDId/D7AkUSNAlmSBLt8gd5QzUVaHoKBU";

  systemd.services.push-certificate = {
    startAt = "daily";
    serviceConfig.Type = "oneshot";
    path = [ pkgs.openssh ];

    script = ''
      ssh -i /etc/ssh/ssh_host_ed25519_key -o BatchMode=yes root@janus.error.tuxcord.net \
        < ${config.security.acme.certs.${domainName}.directory}/full.pem
    '';
  };
}
