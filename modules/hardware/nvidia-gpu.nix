# Add Nvidia GPU configuration
# Must be imported by configuration.nix
# See: https://nixos.wiki/wiki/Nvidia

{ config, lib, pkgs, ... }:

{
  # Declare options
  options = {
    curios.hardware.nvidiaGpu = {
      branch = lib.mkOption {
        type = lib.types.enum [
          "beta"
          "bleeding_edge"
          "stable"
          "latest"
          "legacy_580"
          "new_feature"
          "production"
        ];
        default = "production";
        description = "Nvidia GPU driver branch to use.";
        example = "stable";
      };
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enabling Nvidia GPU configuration";
      };
    };
  };

  config = lib.mkIf config.curios.hardware.nvidiaGpu.enable {
    # Use the systemd-boot EFI boot loader.
    boot = {
      # Ban CPU integrated GPU
      blacklistedKernelModules = [ "i915" "nouveau" ];
      # Add kernel params
      kernelParams = [ "nvidia-drm.modeset=1" ];
      # Fixing black screen after system sleep/hibernate
      extraModprobeConfig = ''
        options nvidia NVreg_PreserveVideoMemoryAllocations=0
        options nvidia_modeset vblank_sem_control=0
      '';
    };

    # Nvidia GPU
    # Enable OpenGL
    hardware.graphics = { enable = lib.mkDefault true; };

    # Load nvidia driver for Xorg and Wayland
    services.xserver.enable = lib.mkDefault true;
    services.xserver.videoDrivers = [ "nvidia" ];

    # GPU monitoring tool
    environment.systemPackages = with pkgs; [ nvtop ];

    # Allow unfree packages
    nixpkgs.config.allowUnfree = lib.mkForce true;
    nixpkgs.config.nvidia.acceptLicense = true;

    hardware.nvidia = {
      # Modesetting is REQUIRED.
      modesetting.enable = true;

      # Nvidia power management. Experimental, and can cause sleep/suspend to fail.
      # Enable this if you have graphical corruption issues or application crashes after waking
      # up from sleep. This fixes it by saving the entire VRAM memory to /tmp/ instead
      # of just the bare essentials.
      powerManagement.enable = false;

      # Fine-grained power management. Turns off GPU when not in use.
      # Experimental and only works on modern Nvidia GPUs (Turing or newer).
      powerManagement.finegrained = false;
      # Fine-grained power management require offload to be enabled
      prime.offload.enable = false;
      # Offload require your Nvidia GPU bus ID, find it with the command:
      # lspci -nn -D | grep -i "vga"
      # If lspci shows the Nvidia GPU at "0001:02:03.4" set it to "PCI:2@1:3:4"
      prime.nvidiaBusId = "PCI:1@0:0:0";

      # Use the NVidia open source kernel module (not to be confused with the
      # independent third-party "nouveau" open source driver).
      # Support is limited to the Turing and later architectures. Full list of
      # supported GPUs is at:
      # https://github.com/NVIDIA/open-gpu-kernel-modules#compatible-gpus
      # Only available from driver 515.43.04+
      open = false;

      # Enable the Nvidia settings menu,
      # accessible via `nvidia-settings`.
      nvidiaSettings = true;

      # Optionally, you may need to select the appropriate driver version for your specific GPU.
      # For RTX 50, 40, 30, 20, GTX 16 series use "production" and set open to true !
      # For GeForce 800, 900 and 10 series use "legacy_580"
      branch = lib.mkDefault config.curios.hardware.nvidiaGpu.branch;
    };
  };
}
