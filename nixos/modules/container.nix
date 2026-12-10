{ config, lib, ... }:
let
  cfg = config.container;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.container = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    boot = {
      isContainer = true;
      loader.grub.enable = false;
    };

    networking = {
      networkmanager.enable = false;
      useHostResolvConf = false;
    };

    programs.atop.atopacctService.enable = false;

    services = {
      ntpd-rs.enable = false;
      power-profiles-daemon.enable = false;
    };

    snapper.enable = false;
    sysctl.enable = false;
    virtualisation.podman.enable = false;
    zramSwap.enable = false;
  };
}
