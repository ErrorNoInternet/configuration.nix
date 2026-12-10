{
  config,
  lib,
  pkgs,
  ...
}:
{
  boot.initrd.systemd = {
    extraBin = {
      "mkdir" = "${pkgs.coreutils}/bin/mkdir";
      "date" = "${pkgs.coreutils}/bin/date";
      "stat" = "${pkgs.coreutils}/bin/stat";
      "mv" = "${pkgs.coreutils}/bin/mv";
      "find" = lib.getExe pkgs.findutils;
      "btrfs" = lib.getExe pkgs.btrfs-progs;
    };

    services.impermanence-btrfs-rolling-root = {
      description = "Move Root for Impermanence";

      unitConfig.DefaultDependencies = false;
      serviceConfig.Type = "oneshot";

      requiredBy = [ "initrd.target" ];
      before = [ "sysroot.mount" ];
      requires = [ "initrd-root-device.target" ];
      after = [
        "initrd-root-device.target"
        "local-fs-pre.target"
      ];

      script = ''
        mkdir -p /impermanence_tmp
        mount /dev/disk/by-label/${config.host.name} /impermanence_tmp || mount /dev/disk/by-label/NIXOS_SD /impermanence_tmp

        if [[ -e /impermanence_tmp/@ ]]; then
            timestamp=$(date --date="@$(stat -c %Y /impermanence_tmp/@)" "+%Y-%m-%d_%H:%M:%S")
            mkdir -p /impermanence_tmp/roots
            target=/impermanence_tmp/roots/$timestamp
            suffix=1
            while [[ -e $target ]]; do
                target=/impermanence_tmp/roots/$timestamp_$suffix
                suffix=$((suffix + 1))
            done
            mv /impermanence_tmp/@ "$target"
        fi

        delete_subvolume_recursively() {
            IFS=$'\n'
            for i in $(btrfs subvolume list -o "$1" | cut -f 9- -d ' '); do
                delete_subvolume_recursively "/impermanence_tmp/$i"
            done
            btrfs subvolume delete "$1"
        }

        for i in $(find /impermanence_tmp/roots/ -maxdepth 1 -mtime +30); do
            delete_subvolume_recursively "$i"
        done

        btrfs subvolume create /impermanence_tmp/@
        umount /impermanence_tmp
      '';
    };
  };

  fileSystems = lib.mkIf (!config.boot.isContainer) {
    "/persist".neededForBoot = true;
  };

  services.openssh.hostKeys =
    let
      statePath = config.environment.persistence."/persist".persistentStoragePath + "/etc/ssh";
    in
    [
      {
        path = statePath + "/ssh_host_rsa_key";
        type = "rsa";
        bits = 4096;
      }
      {
        path = statePath + "/ssh_host_ed25519_key";
        type = "ed25519";
      }
    ];

  environment.persistence."/persist" = {
    enable = true;
    hideMounts = true;

    directories = [
      "/etc/mullvad-vpn"
      "/export"
      "/mnt"
      "/root/.ssh"
      "/srv"
      "/var/db/sudo/lectured"
      "/var/lib/bluetooth"
      "/var/lib/containers"
      "/var/lib/nfs"
      "/var/lib/nixos"
      "/var/lib/systemd/backlight"
      "/var/lib/systemd/coredump"
      "/var/lib/systemd/timesync"
      "/var/log"
    ];

    files = [
      "/etc/machine-id"
      "/etc/ssh/ssh_host_ed25519_key"
      "/etc/ssh/ssh_host_ed25519_key.pub"
      "/etc/ssh/ssh_host_rsa_key"
      "/etc/ssh/ssh_host_rsa_key.pub"
      "/var/lib/systemd/credential.secret"
    ];
  };
}
