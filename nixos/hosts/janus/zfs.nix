{
  config,
  lib,
  pkgs,
  self,
  ...
}:
let
  patchZfs =
    package:
    package.overrideAttrs (old: {
      patches = old.patches ++ [ ./zfs-chacha20-poly1305.patch ];
    });
in
{
  age.secrets = {
    ntfy.file = "${self}/agenix/ntfy.age";
    zfs = {
      file = "${self}/agenix/zfs/janus.age";
      path = "/etc/zfs/keys/drive1";
    };
  };

  networking.hostId = "e08ce60e";

  boot = {
    supportedFilesystems = [ "zfs" ];

    zfs = {
      package = patchZfs pkgs.zfs;
      modulePackage = patchZfs config.boot.kernelPackages.${pkgs.zfs.kernelModuleAttribute};

      extraPools = [ "drive1" ];
      forceImportRoot = false;
    };
  };

  services.zfs = {
    autoScrub.enable = true;
    trim.enable = false;

    autoSnapshot = {
      enable = true;
      flags = "-k -p --utc";

      daily = 31;
      weekly = 8;
    };

    zed.settings = {
      ZED_NOTIFY_VERBOSE = true;
      ZED_NTFY_TOPIC = "$(. ${config.age.secrets.ntfy.path}; echo $TOPIC_janus)";
    };
  };

  systemd = {
    services.zfs-mount.unitConfig.RequiresMountsFor = "/mnt";

    timers = lib.genAttrs [ "zfs-snapshot-frequent" "zfs-snapshot-hourly" ] (_: {
      enable = false;
    });
  };
}
