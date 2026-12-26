{
  inputs,
  packages,
  pkgs,
  ...
}:
let
  serein = pkgs.callPackage "${inputs.serein}/packaging/nix/package.nix" {
    inherit (pkgs.rustPackages_1_100) rustPlatform;
  };
in
{
  environment.persistence."/persist".directories = [
    "/var/lib/cups"
    "/var/lib/OpenRGB"
  ];

  services = {
    printing = {
      enable = true;
      drivers = with pkgs; [
        brlaser
        hplip
      ];
    };

    hardware.openrgb = {
      enable = true;
      package = pkgs.openrgb-with-all-plugins;
    };

    sunshine = {
      enable = true;
      package = packages.sunshine;

      capSysAdmin = true;
      openFirewall = true;

      applications = {
        env.PATH = "$(PATH):$(HOME)/.local/bin";
        apps = [
          {
            name = "Desktop";
            image-path = "desktop.png";
          }
          {
            name = "Steam Big Picture";
            image-path = "steam.png";
            detached = [ "sudo -u error setsid steam steam://open/bigpicture" ];
            prep-cmd = [
              {
                undo = "sudo -u error setsid steam steam://close/bigpicture";
              }
            ];
          }
        ];
      };

      settings = {
        capture = "kms";
        encoder = "vaapi";
        global_prep_cmd = builtins.toJSON [
          {
            do = "niri msg action power-on-monitors || true";
          }
        ];
        hevc_mode = 1;
        key_rightalt_to_key_win = true;
        upnp = true;
        wan_encryption_mode = 2;
      };
    };
  };

  users.users.error.extraGroups = [
    "uinput"
    "wireshark"
  ];

  development = {
    enable = true;
    java.enable = true;
  };
  gaming.enable = true;
  graphical.enable = true;
  hyprland.enable = true;
  kmscon.enable = true;
  niri.enable = true;
  spicetify.enable = true;

  programs = {
    aerc.enable = true;
    btop.variant = "cuda";

    clash-verge = {
      enable = true;
      serviceMode = true;
      tunMode = true;
    };

    dash.enable = true;

    irssi.enable = true;

    wireshark = {
      enable = true;
      package = pkgs.wireshark;
    };

    sbox = {
      enable = true;
      shellHook = ''
        export fish_greeting=
        export FISH_THEME_CONFIGURED=1
        export SHELL=bash
      '';
    };
  };

  environment.systemPackages = with pkgs; [
    android-file-transfer
    android-mic
    android-studio
    android-tools
    antigravity-cli
    chromium
    codex
    concord-tui
    distrobox
    duperemove
    eilmeldung
    exfatprogs
    gimp3-with-plugins
    iamb
    imhex
    intellij-idea
    libreoffice-stable
    llama-cpp-cuda
    localsend
    lsfg-vk
    lsfg-vk-ui
    newsboat
    nheko
    nix-init
    obsidian
    opencode
    oxipng
    packages.hecatectl
    pi
    qbittorrent
    qpwgraph
    scrcpy
    serein
    songrec
    sqlit-tui
    stress-ng
    wechat
    wine
    wireguard-tools
    yt-dlp
  ];
}
