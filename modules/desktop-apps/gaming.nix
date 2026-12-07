# Gaming related packages.

{ config, lib, pkgs, ... }:

{
  # Declare options
  options = {
    curios.desktop.gaming = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description =
          "Enable Gaming applications: gamemoderun, Input-Remapper.";
      };
      heroic.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Heroic Games Launcher";
      };
      openrgb.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Open Source RGB lighting control.";
      };
      retroarchFree.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "RetroArch with free (libre-licensed) libretro cores.";
      };
      retroarchFull.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description =
          "RetroArch with all libretro cores, including non-free licenses.";
      };
      steam = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Steam and ProtonGE for Steam.";
        };
        bigpicture.autoStart = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description =
            "Launch Steam in big picture mode on user desktop login.";
          example = false;
        };
      };
    };
  };

  # Declare configuration
  config = lib.mkIf config.curios.desktop.gaming.enable {
    # retroarch-free and retroarch-full both provide the "retroarch" binary:
    # only one of them can be enabled at a time.
    assertions = [{
      assertion = !(config.curios.desktop.gaming.retroarchFree.enable
        && config.curios.desktop.gaming.retroarchFull.enable);
      message =
        "Enable only one of curios.desktop.gaming.retroarchFree.enable or curios.desktop.gaming.retroarchFull.enable (both ship the 'retroarch' binary).";
    }];
    # Activate ntsync Linux kernel module
    # for proton-ge 10-9+ / Linux kernel 6.14.2+ - Note: LTS kernel is now 6.18+
    boot.kernelModules = [ "ntsync" ];
    # Steam
    # unfree packages required for Steam and Lutris
    nixpkgs.config.allowUnfree = lib.mkForce true;
    programs.steam = {
      enable = lib.mkDefault config.curios.desktop.gaming.steam.enable;
      #remotePlay.openFirewall = true; # Open ports in the firewall for Steam Remote Play
      #dedicatedServer.openFirewall = true; # Open ports in the firewall for Source Dedicated Server
      #localNetworkGameTransfers.openFirewall = true; # Open ports in the firewall for Steam Local Network Game Transfers
      extraCompatPackages = with pkgs;
        [
          proton-ge-bin # proton-ge-custom by GloriousEggroll
        ];
    };
    services = {
      # OpenRGB
      hardware.openrgb = {
        enable = lib.mkDefault config.curios.desktop.gaming.openrgb.enable;
        package = pkgs.openrgb-with-all-plugins;
        server.port = 6742;
      };
      # Input-remapper
      input-remapper = { enable = true; };
    };

    environment.systemPackages = [
      # In Steam, set game property > launch option to "gamemoderun %command%" for Windows only games.
      # See: https://www.protondb.com/ for more launch options.
      # See: https://github.com/FeralInteractive/gamemode
      pkgs.gamemode
      pkgs.steam-run
      (lib.mkIf config.curios.desktop.gaming.steam.bigpicture.autoStart
        (pkgs.makeAutostartItem {
          name = "steam";
          package = pkgs.steam;
          appendExtraArgs = [ "--bigpicture" ];
        }))
    ] ++ lib.optionals config.curios.desktop.gaming.heroic.enable [
      pkgs.heroic
    ]
    # pkgs.retroarch is the bare frontend with NO cores: use retroarch-free
    # (libre cores only) or retroarch-full (all cores). Both wrappers embed
    # the cores, assets, core-info files and joypad autoconfig paths via a
    # declarative retroarch.cfg, so no extra packages are needed here.
      ++ lib.optionals config.curios.desktop.gaming.retroarchFree.enable
      [ pkgs.retroarch-free ]
      ++ lib.optionals config.curios.desktop.gaming.retroarchFull.enable
      [ pkgs.retroarch-full ];
  };
}
