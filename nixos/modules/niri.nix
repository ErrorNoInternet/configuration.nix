{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.niri;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.niri = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    programs.niri = {
      enable = true;
      useNautilus = false;
    };

    xdg.portal.config.niri = {
      default = lib.mkForce [ "gtk" ];

      "org.freedesktop.impl.portal.ScreenCast" = "gnome";
      "org.freedesktop.impl.portal.Screenshot" = "gnome";
    };

    systemd.user.services.niri.serviceConfig = {
      CPUSchedulingPolicy = "rr";
      CPUSchedulingPriority = 1;
      CPUSchedulingResetOnFork = true;
    };

    environment.systemPackages = [ pkgs.xwayland-satellite ];
  };
}
