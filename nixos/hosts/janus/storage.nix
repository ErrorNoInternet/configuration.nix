{ config, pkgs, ... }:
{
  borgmatic.enable = true;

  fileSystems."/mnt/drive3" = {
    device = "/dev/disk/by-uuid/6a03c0f9-5c76-4a08-9091-aba7239a6429";
    fsType = "btrfs";
    options = [
      "noauto"
      "x-systemd.automount"
    ];
  };

  services = {
    btrfs.autoScrub = {
      enable = true;
      fileSystems = [ "/mnt/drive3" ];
    };

    snapper.configs.drive3 = {
      SUBVOLUME = "/mnt/drive3";
      TIMELINE_CREATE = true;
      TIMELINE_CLEANUP = true;

      TIMELINE_LIMIT_HOURLY = 24;
      TIMELINE_LIMIT_DAILY = 14;
      TIMELINE_LIMIT_MONTHLY = 1;
      TIMELINE_LIMIT_YEARLY = 0;
    };
  };

  systemd = {
    timers.borgmatic.timerConfig.OnCalendar = [
      ""
      "*-*-1/3"
    ];

    services = {
      "btrfs-scrub@".unitConfig = {
        OnFailure = "btrfs-scrub-notify@%i.service";
        OnSuccess = "btrfs-scrub-notify@%i.service";
      };

      "btrfs-scrub-notify@" = {
        serviceConfig = {
          EnvironmentFile = config.age.secrets.ntfy.path;
          Type = "oneshot";
        };

        path = with pkgs; [
          btrfs-progs
          ntfy-sh
        ];

        scriptArgs = "%f";
        script = ''
          NTFY_TOPIC=$TOPIC_janus ntfy publish -p urgent -T floppy_disk -t "Scrub finished on $1" "$(btrfs scrub status "$1")"
        '';
      };
    };
  };
}
