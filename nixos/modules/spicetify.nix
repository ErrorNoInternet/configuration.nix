{
  config,
  inputs',
  lib,
  pkgs,
  self,
  ...
}:
let
  cfg = config.spicetify;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.spicetify = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    programs.spicetify =
      let
        spicePkgs = inputs'.spicetify-nix.legacyPackages;
      in
      {
        enable = true;

        # TODO: remove when Chromium 161 release
        spotifyPackage = pkgs.spotify.overrideAttrs (old: {
          preFixup =
            (old.preFixup or "")
            + lib.optionalString config.hardware.nvidia.enabled ''
              gappsWrapperArgs+=(
                --set __GLX_VENDOR_LIBRARY_NAME nvidia
                --set __NV_PRIME_RENDER_OFFLOAD 1
                --set __NV_PRIME_RENDER_OFFLOAD_PROVIDER NVIDIA-G0
                --set __VK_LAYER_NV_optimus NVIDIA_only
              )
            '';
        });

        theme = spicePkgs.themes.lucid;
        wayland = if config.hardware.nvidia.enabled then false else null;
        enabledExtensions = with spicePkgs.extensions; [
          adblock
          copyToClipboard
          fullAppDisplayMod
          keyboardShortcut
          songStats
          spicyLyrics
          volumePercentage

          {
            src = self.pins.spicetify-last-fm + "/dist";
            name = "lastfm.js";
          }
        ];
        enabledCustomApps = with spicePkgs.apps; [
          lyricsPlus
          marketplace
          ncsVisualizer

          {
            src = self.pins.spicetify-apps;
            name = "data-porter";
          }
        ];
      };
  };
}
