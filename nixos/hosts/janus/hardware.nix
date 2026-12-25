{ pkgs, ... }:
{
  rpi.enable = true;

  boot.kernelPackages = pkgs.linuxPackages;

  hardware.bluetooth.enable = false;
  services.blueman.enable = false;
}
