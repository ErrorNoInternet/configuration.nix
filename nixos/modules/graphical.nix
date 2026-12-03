{
  config,
  lib,
  pkgs,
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
    fonts.enable = true;
    display.enable = true;

    hardware.block.defaultScheduler = "adios";

    nix = {
      daemonCPUSchedPolicy = "idle";
      daemonIOSchedClass = "idle";
      settings.max-jobs = 8;
    };

    xdg.mime.defaultApplications = {
      "application/pdf" = "org.mozilla.firefox.desktop";
      "image/*" = "vimiv.desktop";
      "x-scheme-handler/mailto" = "aerc.desktop";
    };

    users.users.error.extraGroups = [ "pipewire" ];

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

      pipewire = {
        enable = true;
        pulse.enable = true;
        alsa = {
          enable = true;
          support32Bit = true;
        };

        extraConfig.pipewire."99-ab13x-eq" = {
          "context.modules" = [
            {
              args = {
                "audio.channels" = 2;
                "audio.position" = [
                  "FL"
                  "FR"
                ];
                "capture.props" = {
                  "filter.smart" = true;
                  "filter.smart.name" = "ab13x_eq";
                  "filter.smart.target" = {
                    "node.name" = "alsa_output.usb-Generic_AB13X_USB_Audio_20210726905926-00.analog-stereo";
                  };
                  "media.class" = "Audio/Sink";
                  "node.name" = "ab13x_eq";
                };
                "filter.graph" = {
                  links = [
                    {
                      input = "sub:In";
                      output = "preamp:Out";
                    }
                    {
                      input = "bass:In";
                      output = "sub:Out";
                    }
                    {
                      input = "box:In";
                      output = "bass:Out";
                    }
                    {
                      input = "body:In";
                      output = "box:Out";
                    }
                    {
                      input = "presence:In";
                      output = "body:Out";
                    }
                    {
                      input = "sparkle:In";
                      output = "presence:Out";
                    }
                    {
                      input = "air:In";
                      output = "sparkle:Out";
                    }
                  ];
                  nodes = [
                    {
                      control = {
                        "Mult" = 0.55;
                      };
                      label = "linear";
                      name = "preamp";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 40.0;
                        "Gain" = 0.5;
                        "Q" = 0.8;
                      };
                      label = "bq_peaking";
                      name = "sub";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 105.0;
                        "Gain" = 5.5;
                        "Q" = 0.7;
                      };
                      label = "bq_lowshelf";
                      name = "bass";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 400.0;
                        "Gain" = -3.5;
                        "Q" = 1.0;
                      };
                      label = "bq_peaking";
                      name = "box";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 1700.0;
                        "Gain" = 3.0;
                        "Q" = 1.2;
                      };
                      label = "bq_peaking";
                      name = "body";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 3200.0;
                        "Gain" = 4.0;
                        "Q" = 1.0;
                      };
                      label = "bq_peaking";
                      name = "presence";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 6500.0;
                        "Gain" = 3.0;
                        "Q" = 1.2;
                      };
                      label = "bq_peaking";
                      name = "sparkle";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 10000.0;
                        "Gain" = 2.5;
                        "Q" = 0.7;
                      };
                      label = "bq_highshelf";
                      name = "air";
                      type = "builtin";
                    }
                  ];
                };
                "media.name" = "AB13X Headset Equalizer";
                "node.description" = "AB13X Headset Equalizer";
                "playback.props" = {
                  "node.name" = "ab13x_eq_output";
                  "node.passive" = true;
                };
              };
              name = "libpipewire-module-filter-chain";
            }
          ];
        };
      };

      udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="sound", KERNEL=="controlC*", ATTRS{idVendor}=="001f", ATTRS{idProduct}=="0b21", RUN+="/bin/sh -c 'sleep 1; ${pkgs.alsa-utils}/bin/amixer -c %n -q cset numid=4 4096'"
      '';

      xserver = {
        enable = true;
        excludePackages = [ pkgs.xterm ];
        displayManager.lightdm.enable = false;
      };

      gnome = {
        gnome-keyring.enable = true;
        gcr-ssh-agent.enable = false;
      };

      playerctld.enable = true;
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
      kdeconnect.enable = true;
      nix-ld.libraries = [ pkgs.libglvnd ];
    };

    environment = {
      etc."xdg/wireplumber/wireplumber.conf.d/99-ab13x-headset.conf".text = ''
        monitor.alsa.rules = [
          {
            matches = [
              { device.name = "alsa_card.usb-Generic_AB13X_USB_Audio_20210726905926-00" }
            ]
            actions = { update-props = { api.alsa.soft-mixer = true } }
          }
        ]
      '';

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
        alsa-utils
        bibata-cursors
        cava
        easyeffects
        exiftool
        ffmpeg-full
        galaxy-buds-client
        glib
        gparted
        grim
        intel-gpu-tools
        kdePackages.breeze
        kdePackages.breeze.qt5
        libva-utils
        mesa-demos
        nvtopPackages.full
        osc
        pavucontrol
        playerctl
        pulseaudio
        qalculate-gtk
        ripdrag
        satty
        slurp
        trash-cli
        vulkan-tools
        wev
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
