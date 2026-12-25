{
  networking.firewall.allowedTCPPorts = [ 2049 ];

  services.nfs.server = {
    enable = true;

    exports = ''
      /mnt/drive3   192.168.0.101(rw,no_root_squash)
    '';
  };
}
