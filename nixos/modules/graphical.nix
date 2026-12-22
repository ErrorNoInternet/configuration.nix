{
  config,
  lib,
  pkgs,
  self',
  self,
  ...
}:
let
  cfg = config.graphical;
  inherit (lib)
    mkEnableOption
    mkIf
    mkOption
    types
    ;
in
{
  options.graphical = {
    enable = mkEnableOption "";

    gtkTheme = mkOption {
      default =
        with pkgs;
        if config.scheme.slug == "kanagawa" then
          {
            packages = [
              colloid-icon-theme
              self'.packages.kanagawa-gtk-theme
            ];
            iconName = "Colloid-Dark";
            name = "Kanagawa-Dark";
          }
        else if config.scheme.slug == "nord" then
          {
            packages = [
              (colloid-gtk-theme.override { tweaks = [ "nord" ]; })
              (colloid-icon-theme.override { schemeVariants = [ "nord" ]; })
            ];
            iconName = "Colloid-Dark-Nord";
            name = "Colloid-Dark-Nord";
          }
        else
          {
            packages = [
              colloid-gtk-theme
              colloid-icon-theme
            ];
            iconName = "Colloid-Dark";
            name = "Colloid-Dark";
          };
      type = types.attrs;
    };

    monitors = mkOption {
      default = [ ];
      type = types.listOf (
        types.submodule {
          options = {
            output = mkOption { type = types.str; };

            mode = mkOption {
              type = types.str;
              default = "preferred";
            };

            position = mkOption {
              type = types.str;
              default = "auto";
            };

            scale = mkOption {
              type = types.raw;
              default = 1;
            };

            extra = mkOption {
              type = types.attrsOf types.raw;
              default = { };
            };
          };
        }
      );
    };

    repeatDelay = mkOption {
      default = 200;
      type = types.int;
    };

    repeatRate = mkOption {
      default = 50;
      type = types.int;
    };
  };

  config = mkIf cfg.enable {
    hardware.block.defaultScheduler = "adios";

    systemd = {
      services.nix-daemon.serviceConfig.CPUQuota = "800%";
      slices.user.sliceConfig.MemoryLow = "25%";
    };

    nix = {
      daemonCPUSchedPolicy = "idle";
      daemonIOSchedClass = "idle";

      settings = {
        cores = 4;
        max-jobs = 8;
      };
    };

    xdg.mime.defaultApplications = {
      "application/pdf" = "firefox.desktop";
      "image/*" = "vimiv.desktop";
      "text/html" = "firefox.desktop";
      "x-scheme-handler/http" = "firefox.desktop";
      "x-scheme-handler/https" = "firefox.desktop";
      "x-scheme-handler/mailto" = "aerc.desktop";
    };

    security.pam.services.ly.enableGnomeKeyring = true;

    services = {
      scx-loader = {
        enable = true;
        config.default_sched = "scx_bpfland";
      };

      displayManager.ly = {
        enable = true;

        settings = {
          animation = "colormix";
          brightness_down_cmd = "${pkgs.brightnessctl}/bin/brightnessctl -q -n -d intel_backlight s 5%-";
          brightness_up_cmd = "${pkgs.brightnessctl}/bin/brightnessctl -q -n -d intel_backlight s +5%";
          clock = "%c";
          colormix_col1 = "0x005277C3";
          colormix_col2 = "0x007EBAE4";
          colormix_col3 = "0x205277C3";
          corner_bottom_left = "";
          corner_top_left = "";
          default_input = "password";
          save_file_dir = "/var/lib/ly";
          session_log = ".local/state/ly-session.log";
        };
      };

      xserver = {
        enable = true;
        excludePackages = [ pkgs.xterm ];
        displayManager.lightdm.enable = false;
      };

      gnome = {
        gnome-keyring.enable = true;
        gcr-ssh-agent.enable = false;
      };
    };

    i18n.inputMethod = {
      enable = true;
      type = "fcitx5";
      fcitx5 = {
        waylandFrontend = true;
        addons = with pkgs; [
          fcitx5-gtk
          fcitx5-pinyin-minecraft
          fcitx5-pinyin-zhwiki
          qt6Packages.fcitx5-chinese-addons
        ];
      };
    };

    programs = {
      appimage = {
        enable = true;
        binfmt = true;

        package = pkgs.appimage-run.override {
          extraPkgs =
            pkgs: with pkgs; [
              pipewire
            ];
        };
      };
      dconf.enable = true;
      discord.enable = true;
      firefox.enable = true;
      gdk-pixbuf.modulePackages = [ pkgs.librsvg ];
      gpu-screen-recorder.enable = true;
      kdeconnect.enable = true;
      nix-ld.libraries = [ pkgs.libglvnd ];
    };

    environment = {
      persistence."/persist" = {
        directories = [
          "/var/lib/ly"
        ];
      };

      sessionVariables = {
        BROWSER = "firefox";

        GLFW_IM_MODULE = "ibus";
        QT_IM_MODULE = "fcitx";
        XMODIFIERS = "@im=fcitx";
      };

      systemPackages = with pkgs; [
        (vimiv-qt.overrideAttrs (_: {
          src = self.pins.vimiv-qt;
        }))

        bibata-cursors
        exiftool
        ffmpeg-full
        glib
        gparted
        gpu-screen-recorder-gtk
        grim
        hyprpicker
        intel-gpu-tools
        kdePackages.breeze
        kdePackages.breeze.qt5
        kdePackages.kimageformats
        libnotify
        libva-utils
        mesa-demos
        nvtop
        osc
        qalculate-gtk
        qt5.qtgraphicaleffects
        qt5.qtimageformats
        qt6.qt5compat
        qt6.qtimageformats
        quickshell
        ripdrag
        satty
        self'.packages.gamma-control
        slurp
        trash-cli
        vulkan-tools
        wev
        wl-clipboard
        wl-mirror
        wl-screenrec
        wlr-randr
        xdg-user-dirs
        ydotool
      ];
    };

    nixpkgs.config.permittedInsecurePackages = [
      "olm-3.2.16"
    ];
  };
}
