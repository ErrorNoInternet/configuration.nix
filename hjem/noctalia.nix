{ osConfig, pkgs, ... }:
let
  home = osConfig.hjem.users.error.directory;
  pictures = "${home}/media/pictures";
in
{
  programs.noctalia = {
    inherit (osConfig.graphical) enable;
    package = pkgs.noctalia;
    systemd.enable = true;

    settings = {
      audio = {
        colorize_icons = true;
        enable_overdrive = true;
        enable_sounds = true;
      };

      bar.default = {
        background_opacity = 0.75;
        capsule = true;
        capsule_padding = 10.0;
        capsule_thickness = 0.74;
        center = [ ];
        end = [
          "privacy"
          "recorder"
          "tray"
          "notifications"
          "group:resources"
          "group:rf"
          "volume"
          "battery"
          "clock"
        ];
        layer = "auto";
        margin_ends = 0;
        padding = 10;
        position = "left";
        radius = 0;
        start = [
          "launcher"
          "workspaces"
          "media"
        ];
        thickness = 40;

        dead_zone = {
          click_through = false;

          actions = {
            left = "panel-toggle control-center home";
            middle = "bar-reserve-toggle";
            right = "settings-toggle";
          };
        };

        capsule_group = [
          {
            accordion = false;
            accordion_direction = "end";
            enabled = true;
            fill = "surface_container";
            id = "resources";
            members = [
              "cpu"
              "ram"
              "sysmon_swap"
              "sysmon_disk"
              "network_rx"
              "network_tx"
            ];
            opacity = 1.0;
            padding = 10.0;
            widget_spacing = 10;
          }
          {
            accordion = false;
            accordion_direction = "end";
            enabled = true;
            fill = "surface_container";
            id = "rf";
            members = [
              "network"
              "bluetooth"
            ];
            opacity = 1.0;
            padding = 10.0;
          }
        ];
      };

      battery.warning_threshold = 30;

      brightness.enable_ddcutil = true;

      calendar = {
        enabled = true;
        refresh_minutes = 60;

        account.personal_google = {
          name = "Google";
          type = "google";
        };
      };

      control_center = {
        hidden_tabs = [ "screen-time" ];
        width = 850;

        shortcuts = [
          { type = "wifi"; }
          { type = "bluetooth"; }
          { type = "caffeine"; }
          { type = "clipboard"; }
          { type = "nightlight"; }
          { type = "noctalia/screen_recorder:toggle"; }
        ];
      };

      desktop_widgets.enabled = false;

      dock.colorize_icons = true;

      location.auto_locate = true;

      lockscreen = {
        tint_intensity = 0.6;
        transition = [ "zoom" ];
        transition_duration = 500;
        wallpaper = "${pictures}/wallpapers/20260919230153_1.jpg";
      };

      lockscreen_widgets = {
        enabled = true;
        schema_version = 2;
        widget_order = [
          "lockscreen-login-box@HDMI-A-1"
          "lockscreen-login-box"
          "lockscreen-widget-0000000000000001"
          "lockscreen-widget-0000000000000002"
        ];

        grid = {
          cell_size = 24;
          major_interval = 4;
          visible = true;
        };

        widget = {
          "lockscreen-login-box@HDMI-A-1" = {
            box_height = 196.0;
            box_width = 810.0;
            cx = 960.0;
            cy = 898.0;
            output = "HDMI-A-1";
            placement_height = 1080.0;
            placement_width = 1920.0;
            rotation = 0.0;
            type = "login_box";

            settings = {
              background_color = "surface_container";
              background_opacity = 0.88;
              background_radius = 12.0;
              center_password_text = false;
              input_opacity = 1.0;
              input_radius = 6.0;
              layout = "regular";
              show_caps_lock = true;
              show_keyboard_layout = true;
              show_login_button = true;
              show_media = true;
              show_password_reveal = true;
              show_session_buttons = true;
              show_unlock_hint = true;
              show_weather = true;
            };
          };

          lockscreen-login-box = {
            box_height = 196.0;
            box_width = 810.0;
            cx = 960.0;
            cy = 854.0;
            output = "eDP-1";
            placement_height = 1080.0;
            placement_width = 1920.0;
            rotation = 0.0;
            type = "login_box";

            settings = {
              background_color = "surface_container";
              background_opacity = 0.88;
              background_radius = 12.0;
              center_password_text = false;
              input_opacity = 1.0;
              input_radius = 12.0;
              layout = "regular";
              show_caps_lock = true;
              show_keyboard_layout = true;
              show_login_button = true;
              show_media = true;
              show_password_reveal = false;
              show_session_buttons = true;
              show_unlock_hint = false;
              show_weather = false;
            };
          };

          lockscreen-widget-0000000000000001 = {
            box_height = 160.0;
            box_width = 416.0;
            cx = 960.0;
            cy = 308.0;
            output = "eDP-1";
            placement_height = 1080.0;
            placement_width = 1920.0;
            rotation = 0.0;
            type = "clock";

            settings.background = false;
          };

          lockscreen-widget-0000000000000002 = {
            box_height = 48.0;
            box_width = 336.0;
            cx = 960.0;
            cy = 388.0;
            output = "eDP-1";
            placement_height = 1080.0;
            placement_width = 1920.0;
            rotation = 0.0;
            type = "clock";

            settings = {
              background = false;
              format = "{:%A, %B %d, %Y}";
            };
          };
        };
      };

      notification = {
        background_opacity = 0.75;
        colorize_icons = true;
        filter_order = [ "filter" ];
        keep_dismissed_in_history = false;
        layer = "top";
        position = "bottom_right";

        filter.filter = {
          allow_permanent = true;
          bypass_dnd = false;
          enabled = true;
          match = "discord";
          play_sound = false;
          save_history = true;
          show_toast = true;
        };
      };

      osd = {
        background_opacity = 0.75;

        kinds = {
          dnd = false;
          keyboard_layout = false;
          media = false;
          media_volume = false;
          privacy = false;
        };
      };

      plugin_settings."noctalia/screen_recorder" = {
        audio_source = "both";
        copy_to_clipboard = true;
        directory = "/home/error";
        hide_inactive = true;
        replay_duration = 60;
        replay_enabled = true;
        video_bitrate_mode = "vbr";
        video_quality = "high";
      };

      plugins.enabled = [
        "jamesfeeder/special-workspaces"
        "noctalia/screen_recorder"
        "noctalia/translator"
      ];

      shell = {
        app_icon_color = "on_surface";
        avatar_path = "${pictures}/profiles/ferris_bg.png";
        clipboard_auto_paste = "off";
        clipboard_history_max_entries = 1000;
        font_family = osConfig.fonts.preferredName;
        polkit_agent = true;
        polkit_colorize_icons = true;
        screen_time_colorize_icons = true;
        settings_expand_all_groups = true;

        launcher = {
          auto_paste = "off";
          category_icons_only = true;
          colorize_icons = true;
          layout = "simple";
          show_app_actions = true;

          providers.windows.global = false;
        };

        panel = {
          clipboard_placement = "floating";
          clipboard_position = "top_center";
          control_center_placement = "floating";
          control_center_position = "top_center";
          launcher_placement = "floating";
          launcher_position = "bottom_center";
          polkit_placement = "floating";
          polkit_position = "top_center";
          wallpaper_placement = "floating";
          wallpaper_position = "top_center";
        };

        screenshot.save_to_file = false;

        window_switcher.colorize_icons = true;
      };

      system.monitor = {
        cpu_poll_seconds = 3;
        disk_poll_seconds = 30;
        memory_poll_seconds = 3;
      };

      theme = {
        builtin = "Kanagawa";

        templates = {
          enable_builtin_templates = false;
          enable_community_templates = false;
        };
      };

      wallpaper = {
        directory = "${pictures}/wallpapers";
        transition = [ "honeycomb" ];
        transition_on_startup = true;

        default.path = "${pictures}/wallpapers/slay_the_princess-thorn_14.jpg";
        last.path = "${pictures}/wallpapers/slay_the_princess-thorn_14.jpg";
        monitors.eDP-1.path = "${pictures}/wallpapers/slay_the_princess-thorn_14.jpg";

        favorite = [
          {
            builtin_palette = "Kanagawa";
            palette_source = "builtin";
            path = "${pictures}/wallpapers/slay-the-princess_thorns.jpg";
            theme_mode = "dark";
          }
          { path = "${pictures}/wallpapers/kanagawa.png"; }
          { path = "${pictures}/wallpapers/nord-cyberpunk-night.jpg"; }
          { path = "${pictures}/wallpapers/nord-nixos-pattern.png"; }
          {
            builtin_palette = "Kanagawa";
            palette_source = "builtin";
            path = "${pictures}/wallpapers/slay_the_princess-thorn_14.jpg";
            theme_mode = "dark";
          }
        ];
      };

      widget = {
        active_window.colorize_icons = true;

        cpu.show_value = false;

        ram = {
          label_min_width = 2;
          show_value = false;
        };

        battery.actions.right = "power-cycle";

        clock = {
          font_scale = 1.25;
          format = "{:%H:%M}";
          tooltip_format = "{:%a, %b %d, %H:%M:%S %Z}";
        };

        control-center = {
          custom_image = "${pictures}/icons/NixOS.png";
          custom_image_colorize = true;
        };

        launcher = {
          custom_image = "${pictures}/icons/NixOS.png";
          custom_image_colorize = true;
        };

        media = {
          hide_when_no_media = true;
          max_length = 200;
          rotate_album_art = true;
          show_progress = true;
        };

        network = {
          show_label = false;
          show_vpn_label = true;
        };

        network_rx = {
          network_speed_compact = true;
          show_value = false;
          visualization = "gauge";
        };

        network_tx = {
          network_speed_compact = true;
          show_value = false;
          visualization = "gauge";
        };

        privacy = {
          hide_inactive = true;
          icon_spacing = 6;
        };

        recorder.type = "noctalia/screen_recorder:recorder";

        special-workspaces = {
          font_scale = 1.2;
          hide_inactive = true;
          max_label_chars = 3;
          type = "jamesfeeder/special-workspaces:special-workspaces";
        };

        sysmon_disk = {
          glyph = "device-floppy";
          show_value = false;
          stat = "disk_used_pct";
          type = "sysmon";
        };

        sysmon_swap = {
          show_value = false;
          stat = "swap_pct";
          type = "sysmon";
        };

        taskbar.colorize_icons = true;

        tray.colorize_icons = true;

        volume.actions.middle = "exec pavucontrol || pwvucontrol";

        workspaces = {
          active_pill_size = 1.5;
          colorize_icons = true;
          font_scale = 1.2;
          show_labels = false;
        };
      };
    };
  };
}
