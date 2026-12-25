{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  inherit (config.system.build) toplevel;
  hostPkgs = inputs.nixpkgs.legacyPackages.x86_64-linux;

  configTxt = pkgs.writeText "config.txt" ''
    kernel=u-boot.bin
    arm_64bit=1
    arm_boost=1
    armstub=armstub8-gic.bin
    avoid_warnings=1
    disable_overscan=1
    enable_gic=1
    enable_uart=1
  '';

  rootImage =
    hostPkgs.runCommand "${config.host.name}-root.img"
      {
        nativeBuildInputs = with hostPkgs; [
          btrfs-progs
          nix
          util-linux
        ];
        closure = hostPkgs.closureInfo { rootPaths = [ toplevel ]; };
      }
      ''
        mkdir -p root/{@,@home/.snapshots,@nix/store,@nix/var/nix/profiles,@persist/.snapshots}

        xargs cp -a --reflink=auto -t root/@nix/store < $closure/store-paths
        NIX_STATE_DIR=$PWD/root/@nix/var/nix nix-store --load-db < $closure/registration
        ln -s ${toplevel} root/@nix/var/nix/profiles/system-1-link
        ln -s system-1-link root/@nix/var/nix/profiles/system

        unshare --map-root-user mkfs.btrfs \
          --label ${config.host.name} \
          --compress zstd \
          --rootdir root \
          --shrink \
          --subvol rw:@ \
          --subvol rw:@home \
          --subvol rw:@home/.snapshots \
          --subvol rw:@nix \
          --subvol rw:@persist \
          --subvol rw:@persist/.snapshots \
          $out
      '';
in
{
  config = lib.mkIf config.rpi.enable {
    system.build.sdImage =
      pkgs.runCommand "${config.host.name}-sd.img"
        {
          nativeBuildInputs = with pkgs; [
            dosfstools
            mtools
            util-linux
          ];
        }
        ''
          mkdir firmware
          cp ${pkgs.raspberrypifw}/share/raspberrypi/boot/{fixup4.dat,start4.elf,bcm2711-rpi-4-b.dtb} firmware
          cp ${pkgs.raspberrypi-armstubs}/armstub8-gic.bin firmware
          cp ${pkgs.ubootRaspberryPi4_64bit}/u-boot.bin firmware
          cp ${configTxt} firmware/config.txt
          ${config.boot.loader.generic-extlinux-compatible.populateCmd} -c ${toplevel} -d firmware

          truncate -s 2G firmware.img
          mkfs.vfat -F 32 -n FIRMWARE firmware.img
          mcopy -spm -i firmware.img firmware/* ::

          truncate -s $((8 + 2048 + $(du -m --apparent-size ${rootImage} | cut -f 1) + 1))M $out
          sfdisk $out <<EOT
          label: dos
          start=8M, size=2G, type=c, bootable
          start=2056M, type=83
          EOT
          dd if=firmware.img of=$out bs=1M seek=8 conv=notrunc,sparse
          dd if=${rootImage} of=$out bs=1M seek=2056 conv=notrunc,sparse
        '';
  };
}
