{ config, pkgs, ... }:
{
  hardware = {
    graphics = {
      enable = true;

      extraPackages = with pkgs; [
        intel-media-driver
        ocl-icd
      ];
    };

    nvidia = {
      open = true;

      package = config.boot.kernelPackages.nvidiaPackages.stable.overrideAttrs (old: {
        passthru = old.passthru // {
          open = old.passthru.open.overrideAttrs (old: {
            # TODO: remove once https://github.com/NVIDIA/open-gpu-kernel-modules/pull/1542 is released
            patches = (old.patches or [ ]) ++ [ ./nvidia-dma-mapping.patch ];
          });
        };
      });

      powerManagement.enable = true;

      prime = {
        offload = {
          enable = true;
          enableOffloadCmd = true;
        };

        intelBusId = "PCI:0@0:2:0";
        nvidiaBusId = "PCI:1@0:0:0";
      };
    };
  };

  services.xserver.videoDrivers = [
    "modesetting"
    "nvidia"
  ];

  programs.atop.atopgpu.enable = true;
}
