{
  config,
  lib,
  ...
}:
let
  caches = {
    errornobinaries = {
      url = "https://errornobinaries.cachix.org";
      key = "errornobinaries.cachix.org-1:84oagGNCIsXxBTYmfTiP+lvWje7lIS294iqAtCpFsbU=";
      default = true;
    };
    fenix = {
      url = "https://fenix.cachix.org";
      key = "fenix.cachix.org-1:ecJhr+RdYEdcVgUkjruiYhjbBloIEGov7bos90cZi0Q=";
    };
    nix-cachyos-kernel = {
      url = "https://cache.lantian.pub/lantian";
      key = "lantian:WVGO7vsRMSEN+h7Lp7kv6SAmrkEXgUGbbXm7jMDjBuQ=";
    };
    nix-community = {
      url = "https://nix-community.cachix.org";
      key = "nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=";
      default = true;
    };
    nixos-cuda = {
      url = "https://cache.nixos-cuda.org";
      key = "cache.nixos-cuda.org:74DUi4Ye579gUqzH4ziL9IyiJBlDpMRn9MBN8oNan9M=";
    };
  };

  cfg = config.substituters;
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.substituters = {
    enable = mkEnableOption "" // {
      default = true;
    };

    caches = builtins.mapAttrs (_: values: {
      enable = mkEnableOption "" // {
        default = values.default or false;
      };
    }) caches;
  };

  config = mkIf cfg.enable {
    nix.settings =
      let
        enabledCaches = builtins.filter (name: cfg.caches.${name}.enable) (builtins.attrNames caches);
      in
      {
        substituters = map (name: caches.${name}.url) enabledCaches;
        trusted-public-keys = map (name: caches.${name}.key) enabledCaches;
      };
  };
}
