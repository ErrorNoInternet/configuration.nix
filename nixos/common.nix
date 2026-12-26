{
  config,
  inputs,
  lib,
  pkgs,
  self,
  ...
}:
let
  inherit (lib)
    mkDefault
    mkForce
    mkIf
    optionals
    ;

  sshPorts = config.services.openssh.ports;
in
{
  imports = with inputs; [
    agenix.nixosModules.default
    base16.nixosModule
    disko.nixosModules.default
    hjem.nixosModules.default
    impermanence.nixosModules.default
    inputs.nixcord.nixosModules.nixcord
    nix-index-database.nixosModules.nix-index
    sbox.nixosModules.default
    spicetify-nix.nixosModules.default

    ../hjem
    ./bluetooth.nix
    ./builds.nix
    ./dns.nix
    ./environment.nix
    ./hardware.nix
    ./impermanence.nix
    ./modules
    ./programs
  ];

  _module.args.packages = import ../packages/all.nix { inherit inputs pkgs self; };

  age.secrets = {
    errorPassword.file = ../agenix/users/error.age;
    rootPassword.file = ../agenix/users/root.age;
  };

  documentation = {
    nixos.enable = false;
    man.cache = {
      enable = true;
      generateAtRuntime = true;
    };
  };

  nix = {
    settings = {
      auto-optimise-store = true;
      experimental-features = [
        "flakes"
        "nix-command"
      ];
      log-lines = 500;
      show-trace = true;
      trusted-users = [
        "@wheel"
      ];

      min-free = mkDefault (20 * 1024 * 1024 * 1024);
      max-free = mkDefault (50 * 1024 * 1024 * 1024);
    };

    registry =
      let
        mappedRegistry = lib.mapAttrs' (name: flake: lib.nameValuePair name { inherit flake; }) inputs;
      in
      mappedRegistry // { default = mappedRegistry.nixpkgs; };

    gc = {
      automatic = true;
      dates = "weekly";
      options = "--delete-older-than 30d";
    };
  };

  boot = {
    kernelPackages = mkDefault pkgs.linuxPackages_latest;

    loader = {
      grub = {
        enable = mkDefault true;
        efiSupport = true;
        efiInstallAsRemovable = true;
        device = "nodev";
        splashImage = null;
        configurationLimit = 100;
      };
      timeout = 1;
    };

    initrd.systemd.emergencyAccess = true;
    kernelParams = [
      "boot.shell_on_fail"
    ]
    ++ optionals (!config.zswap.enable) [ "zswap.enabled=0" ];

    binfmt = {
      emulatedSystems = mkIf (pkgs.stdenv.hostPlatform.isx86 && !config.boot.isContainer) [
        "aarch64-linux"
      ];
      preferStaticEmulators = true;
    };

    supportedFilesystems = mkIf (!config.boot.isContainer) [ "nfs" ];
  };

  networking = {
    networkmanager.enable = mkDefault true;

    firewall = {
      enable = mkDefault false;

      allowedUDPPorts = [
        1900
        5353
      ];
      allowedTCPPorts = sshPorts;
    };
  };
  upnp.tcpPorts = sshPorts;

  services = {
    getty = {
      greetingLine = "<<< ${config.system.nixos.distroName} ${config.system.nixos.label} (\\m) - \\l >>>";
      helpLine = mkForce "";
    };

    nscd.enable = false;
    ntpd-rs.enable = mkDefault true;
    openssh.enable = lib.mkDefault true;
    power-profiles-daemon.enable = mkDefault true;
  };

  virtualisation.podman.enable = mkDefault true;

  systemd.coredump.settings.Coredump = {
    ExternalSizeMax = "1G";
    ProcessSizeMax = "4G";
  };

  security.sudo.extraConfig = ''
    Defaults:root,%wheel timestamp_timeout=15
  '';

  zramSwap = {
    enable = mkDefault true;

    algorithm = mkDefault "lzo-rle";
    memoryPercent = 100;
  };

  users.users =
    let
      authorizedKeys = [
        "ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBCylq5DiX8ZeAtoVDWU5fRC3QQccISS40NptVkh+VOPqvGPEUtYf5f/Rh2T6bQrDd5RbsaYepqbSROXsf9b/15s= paradigm"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDzdpxex2GlFVf5G2qsh3Ixa/XCMjnbq4JSTmAev7WYJ error.nointernet@gmail.com"
        "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIZ/2CGqYAIrVV5LWNFbKMopeGAFr1wFlP6nwu+HEgdI moss"
      ];
    in
    {
      root = {
        hashedPasswordFile = config.age.secrets.rootPassword.path;

        openssh.authorizedKeys.keys = authorizedKeys;
      };

      error = {
        hashedPasswordFile = config.age.secrets.errorPassword.path;
        isNormalUser = true;
        shell = pkgs.fish;

        extraGroups = [
          "networkmanager"
          "wheel"
        ];

        openssh.authorizedKeys.keys = authorizedKeys;
      };
    };

  nixpkgs = {
    config.allowUnfree = true;
    overlays = [
      inputs.agenix.overlays.default
      inputs.hyprwm-contrib.overlays.default
      inputs.nix-alien.overlays.default
      inputs.noctalia.overlays.default
      inputs.pi.overlays.default
    ];
  };

  system = {
    configurationRevision = self.rev or self.dirtyRev or null;
    nssModules = mkForce [ ];
    stateVersion = "25.05";
  };

  environment.etc."nixos/current".source = lib.cleanSource ./..;
}
