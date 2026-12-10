{ ... }:
{
  imports = [
    ./graphics.nix
    ./hardware.nix
    ./programs.nix
    ./storage.nix
    ./usbguard.nix
  ];

  substituters.caches = {
    fenix.enable = true;
    nixos-cuda.enable = true;
  };

  kernel = {
    cachyos = {
      enable = true;
      suffix = "lto-x86_64-v3";
    };

    qol.enable = true;
  };

  zswap.enable = true;

  libvirt.enable = true;

  ddns.enable = true;

  services.resolved.settings.Resolve.DNSOverTLS = false;

  time.timeZone = "America/New_York";
}
