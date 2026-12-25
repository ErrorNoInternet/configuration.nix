{ lib, pkgs, ... }:
let
  directory = "/var/lib/tls";
  certificate = "${directory}/errornointernet.tuxcord.net.pem";

  receiveCertificate = pkgs.writeShellApplication {
    name = "receive-certificate";

    runtimeInputs = with pkgs; [
      coreutils
      openssl
      systemd
    ];

    text = ''
      umask 027
      cat > ${certificate}.new
      openssl x509 -checkend 0 -noout -in ${certificate}.new
      openssl pkey -noout -in ${certificate}.new
      chgrp nginx ${certificate}.new
      mv ${certificate}.new ${certificate}
      systemctl reload-or-restart nginx
    '';
  };
in
{
  environment.persistence."/persist".directories = [
    {
      inherit directory;
      group = "nginx";
      mode = "0750";
    }
  ];

  services.nginx.virtualHosts = lib.genAttrs [ "netchat" "share" ] (_: {
    sslCertificate = certificate;
    sslCertificateKey = certificate;
  });

  users.users.root.openssh.authorizedKeys.keys = [
    ''restrict,command="${lib.getExe receiveCertificate}" ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAINxOfqVk56VD9aifCt5OWqUINP/+q5XjSCTv0SsOErHW scout''
  ];
}
