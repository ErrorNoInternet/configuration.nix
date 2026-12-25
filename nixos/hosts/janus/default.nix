{
  imports = [
    ./dynv6.nix
    ./hardware.nix
    ./netchat.nix
    ./nfs.nix
    ./nginx.nix
    ./programs.nix
    ./samba.nix
    ./storage.nix
    ./tls.nix
    ./zfs.nix
  ];

  networking.firewall.enable = true;

  ddns.enable = true;
  fail2ban.enable = true;
  wireguard.server = {
    enable = true;
    interface = "end0";
  };

  services = {
    fail2ban.ignoreIP = [ "192.168.0.101" ];

    resolved.settings.Resolve = {
      DNSOverTLS = false;
      DNSSEC = false;
    };
  };

  boot.kernel.sysctl."net.ipv4.tcp_fin_timeout" = 30;

  time.timeZone = "Asia/Shanghai";
}
