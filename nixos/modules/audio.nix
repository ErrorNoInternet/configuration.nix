{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.audio;
  adapter = "Generic_AB13X_USB_Audio_20210726905926-00";
  card = "alsa_card.usb-${adapter}";
  sink = "alsa_output.usb-${adapter}.analog-stereo";
  inherit (lib)
    mkEnableOption
    mkIf
    ;
in
{
  options.audio = {
    enable = mkEnableOption "" // {
      default = config.graphical.enable;
    };
  };

  config = mkIf cfg.enable {
    users.users.error.extraGroups = [ "pipewire" ];

    services = {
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
                    "node.name" = sink;
                  };
                  "media.class" = "Audio/Sink";
                  "node.name" = "ab13x_eq";
                };
                "filter.graph" = {
                  links = [
                    {
                      input = "sub_boost:In";
                      output = "preamp:Out";
                    }
                    {
                      input = "low_shelf:In";
                      output = "sub_boost:Out";
                    }
                    {
                      input = "presence_cut:In";
                      output = "low_shelf:Out";
                    }
                    {
                      input = "high_shelf:In";
                      output = "presence_cut:Out";
                    }
                  ];
                  nodes = [
                    {
                      control = {
                        "Mult" = 0.65;
                      };
                      label = "linear";
                      name = "preamp";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 55.0;
                        "Gain" = 6.0;
                        "Q" = 0.6;
                      };
                      label = "bq_peaking";
                      name = "sub_boost";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 600.0;
                        "Gain" = -10.0;
                        "Q" = 0.7;
                      };
                      label = "bq_lowshelf";
                      name = "low_shelf";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 3500.0;
                        "Gain" = -2.0;
                        "Q" = 1.0;
                      };
                      label = "bq_peaking";
                      name = "presence_cut";
                      type = "builtin";
                    }
                    {
                      control = {
                        "Freq" = 10000.0;
                        "Gain" = 10.0;
                        "Q" = 0.7;
                      };
                      label = "bq_highshelf";
                      name = "high_shelf";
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

        wireplumber.extraConfig."99-ab13x-headset"."monitor.alsa.rules" = [
          {
            actions.update-props."api.alsa.soft-mixer" = true;
            matches = [ { "device.name" = card; } ];
          }
          {
            actions.update-props = {
              "dither.method" = "wannamaker3";
              "dither.noise" = 1;
            };
            matches = [ { "node.name" = sink; } ];
          }
        ];
      };

      udev.extraRules = ''
        ACTION=="add", SUBSYSTEM=="sound", KERNEL=="controlC*", ATTRS{idVendor}=="001f", ATTRS{idProduct}=="0b21", RUN+="/bin/sh -c 'sleep 1; ${pkgs.alsa-utils}/bin/amixer -c %n -q cset numid=4 4096'"
      '';

      playerctld.enable = true;
    };

    environment = {
      systemPackages = with pkgs; [
        alsa-utils
        cava
        easyeffects
        galaxy-buds-client
        pavucontrol
        playerctl
        pulseaudio
      ];
    };
  };
}
