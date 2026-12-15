{
  config,
  inputs',
  lib,
  pkgs,
  self',
  ...
}:
let
  cfg = config.hyprland;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.hyprland = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    programs.hyprland = {
      enable = true;
      withUWSM = true;

      package = lib.makeOverridable (
        {
          enableXWayland ? true,
        }:
        pkgs.symlinkJoin {
          name = "${pkgs.hyprland.name}-uwsm";
          paths = [ (pkgs.hyprland.override { inherit enableXWayland; }) ];
          postBuild = ''
            rm "$out/share/wayland-sessions/hyprland.desktop"
          '';
          passthru = {
            inherit (pkgs.hyprland) version;
            providedSessions = [ "hyprland-uwsm" ];
          };
        }
      ) { };
    };

    environment.systemPackages = [
      inputs'.hyprwm-contrib.packages.grimblast
      self'.packages.scratchpad
    ];
  };
}
