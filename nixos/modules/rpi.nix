{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.rpi;
  device = "/dev/disk/by-label/${config.host.name}";
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.rpi = {
    enable = mkEnableOption "";
  };

  config = mkIf cfg.enable {
    boot = {
      growPartition = true;

      loader = {
        grub.enable = false;
        generic-extlinux-compatible = {
          enable = true;
          configurationLimit = 10;
        };
      };

      kernelParams = [
        "console=ttyS0,115200n8"
        "console=ttyAMA0,115200n8"
        "console=tty0"
        "root=${device}"
        "rootfstype=btrfs"
        "rootflags=subvol=@"
        "rootwait"
      ];

      initrd.kernelModules = [
        "zstd"
        "btrfs"
      ];
    };

    fileSystems =
      let
        defaultOptions = [ "compress=zstd" ];
        fsType = "btrfs";
      in
      {
        "/" = {
          inherit device fsType;
          autoResize = true;
          options = [ "subvol=@" ] ++ defaultOptions;
        };
        "/home" = {
          inherit device fsType;
          neededForBoot = true;
          options = [ "subvol=@home" ] ++ defaultOptions;
        };
        "/nix" = {
          inherit device fsType;
          options = [
            "subvol=@nix"
            "noatime"
          ]
          ++ defaultOptions;
        };
        "/persist" = {
          inherit device fsType;
          options = [ "subvol=@persist" ] ++ defaultOptions;
        };
        "/boot" = {
          device = "/dev/disk/by-label/FIRMWARE";
          fsType = "vfat";
          options = [ "nofail" ];
        };
      };

    nixpkgs.overlays =
      let
        patchUboot = old: {
          extraConfig = ''
            CONFIG_CMD_BTRFS=y
            CONFIG_ZSTD=y
            # CONFIG_USB is not set
            # CONFIG_USE_PREBOOT is not set
          '';

          postPatch = old.postPatch + ''
            substituteInPlace board/raspberrypi/rpi/rpi.c --replace-fail \
              "static phys_addr_t discovered_ram_size;" \
              "static phys_addr_t discovered_ram_size __section(\".data\");"
          '';
        };
      in
      [
        (_final: prev: {
          ubootRaspberryPi3_64bit = prev.ubootRaspberryPi3_64bit.overrideAttrs patchUboot;
          ubootRaspberryPi4_64bit = prev.ubootRaspberryPi4_64bit.overrideAttrs patchUboot;
        })
      ];

    services = {
      ntpd-rs.enable = false;
      timesyncd.settings.Time.SaveIntervalSec = "30min";
    };

    environment.systemPackages = [ pkgs.libraspberrypi ];
  };
}
