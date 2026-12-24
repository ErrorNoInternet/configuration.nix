{
  config,
  inputs',
  inputs,
  lib,
  pkgs,
  self',
  self,
  ...
}:
let
  inherit (lib) mkDefault mkForce;

  neovim = pkgs.callPackage ../../packages/neovim {
    inherit inputs self;
    schemeSlug = config.scheme.slug;
  };
in
{
  imports = [
    ./aerc.nix
    ./btop.nix
    ./dash.nix
    ./discord.nix
    ./htop.nix
    ./irssi.nix
    ./yazi
  ];

  services = {
    mullvad-vpn.enable = mkDefault true;
  };

  programs = {
    atop = {
      enable = true;
      setuidWrapper.enable = true;
    };

    fish = {
      enable = true;

      shellAliases = mkForce { };
      shellInit = /* fish */ ''
        set -U fish_greeting
      '';
      useBabelfish = true;
    };

    fuse.userAllowOther = true;

    git = {
      enable = true;
      lfs.enable = true;
    };

    gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
    };

    mosh.enable = true;

    nix-index-database.comma.enable = true;

    nix-index = {
      enableBashIntegration = false;
      enableFishIntegration = false;
      enableZshIntegration = false;
    };

    nix-ld.enable = true;
  };

  environment.systemPackages = with pkgs; [
    (lib.lowPrio gcc)
    _7zz
    atuin
    bat
    bc
    binsort
    btdu
    bubblewrap
    cachix
    cmatrix
    compsize
    copyparty
    croc
    delta
    difftastic
    dix
    dmidecode
    dnsutils
    doggo
    dua
    duf
    dust
    dwarfs
    e2fsprogs
    efibootmgr
    ethtool
    eza
    fastfetch
    fd
    file
    fuse-archive
    gcal
    gnumake
    gnupg
    hdparm
    hwatch
    hydra-check
    inputs'.agenix.packages.default
    inputs'.disko.packages.default
    inputs'.nix-alien.packages.default
    inputs'.zmem.packages.default
    inxi
    iw
    jq
    jujutsu
    killall
    lazyjj
    libqalculate
    lm_sensors
    lowfi
    lsof
    man-pages
    manix
    microfetch
    miniupnpc
    multipath-tools
    ncdu
    neovim
    netwatch
    nh
    nix-output-monitor
    nix-tree
    nmap
    npins
    nurl
    nvme-cli
    openssl
    parted
    patchelf
    pciutils
    perf
    poop
    powertop
    procs
    progress
    pstree
    pv
    python3
    python3.pkgs.bpython
    python3.pkgs.btrfs
    rclone
    ripgrep
    s-tui
    screen
    self'.packages.btrfs-map-physical
    self'.packages.pagein
    self'.packages.tmux
    smartmontools
    smem
    socat
    squashfsTools
    sshfs
    sysstat
    tcpdump
    traceroute
    translate-shell
    trickle
    try
    tz
    unzip
    usbutils
    vgrep
    vim
    whois
    wol
    xfsprogs
  ];
}
