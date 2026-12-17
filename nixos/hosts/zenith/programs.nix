{
  inputs',
  pkgs,
  self',
  ...
}:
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
      package = self'.packages.sunshine;

      capSysAdmin = true;
      openFirewall = true;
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
    claude-code
    codex
    concord-tui
    distrobox
    duperemove
    eilmeldung
    exfatprogs
    gimp3-with-plugins
    iamb
    imhex
    inputs'.pi.packages.default
    inputs'.serein.packages.default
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
    qbittorrent
    qpwgraph
    scrcpy
    self'.packages.hecatectl
    songrec
    sqlit-tui
    stress-ng
    wechat
    wine
    wireguard-tools
    yt-dlp
  ];
}
