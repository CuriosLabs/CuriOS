# COSMIC desktop environment

{ config, lib, pkgs, ... }: {
  # Declare options
  options = {
    curios.cosmic = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable the COSMIC desktop environment.";
      };
      orca = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description =
          "Enable screen reader for blind or visually impaired people.";
      };
    };
  };

  # Declare configuration
  config = lib.mkIf config.curios.cosmic.enable {
    # Cosmic Desktop Env
    services = {
      desktopManager.cosmic = {
        enable = true;
        xwayland.enable = true;
      };
      displayManager.cosmic-greeter = {
        enable = true;
        package = pkgs.cosmic-greeter;
      };
      orca.enable = lib.mkForce config.curios.cosmic.orca;
    };

    # cosmic-greeter's compositor does not pick up the system keyboard layout
    # (upstream pop-os/cosmic-greeter#519): write its xkb_config from the system
    # layout. The file is root-owned so the greeter cannot rewrite it to "us".
    systemd.tmpfiles.settings.cosmic-greeter-xkb = {
      "/var/lib/cosmic-greeter".d = {
        user = "cosmic-greeter";
        group = "cosmic-greeter";
        mode = "0755";
      };
      "/var/lib/cosmic-greeter/.config".d = {
        user = "cosmic-greeter";
        group = "cosmic-greeter";
        mode = "0755";
      };
      "/var/lib/cosmic-greeter/.config/cosmic".d = {
        user = "cosmic-greeter";
        group = "cosmic-greeter";
        mode = "0755";
      };
      "/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicComp".d = {
        user = "cosmic-greeter";
        group = "cosmic-greeter";
        mode = "0755";
      };
      "/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicComp/v1".d = {
        user = "cosmic-greeter";
        group = "cosmic-greeter";
        mode = "0755";
      };
      "/var/lib/cosmic-greeter/.config/cosmic/com.system76.CosmicComp/v1/xkb_config".f =
        {
          user = "root";
          group = "root";
          mode = "0644";
          # `or "us"`: fallback when modules/system.nix is not imported (standalone tests)
          argument = ''
            (
              rules: "",
              model: "pc105",
              layout: "${config.curios.system.keyboard or "us"}",
              variant: "",
              options: None,
              repeat_delay: 600,
              repeat_rate: 25,
            )
          '';
        };
    };

    environment = {
      cosmic.excludePackages = [ ];
      systemPackages = with pkgs; [
        jq
        lld
        lswt
        isocodes
        xdg-utils
        xdg-user-dirs
      ];
      # TODO: link "${pkgs.isocodes}/share/iso-codes/" to /usr/share/iso-codes/ - XDG_DATA_DIRS ??

      # Env variables
      sessionVariables = {
        # Hint Electron apps to use Wayland
        NIXOS_OZONE_WL = "1";
        XDG_CONFIG_HOME = "$HOME/.config";
      };

      # XDG user directories defaults
      # $HOME directories are updated by xdg-user-dirs-update
      etc."xdg/user-dirs.defaults".text = ''
        DESKTOP=Desktop
        DOWNLOAD=Downloads
        DOCUMENTS=Documents
        MUSIC=Music
        PICTURES=Pictures
        VIDEOS=Videos
        PROJECTS=Projects
      '';
    };

    # systemd user services
    systemd.user.services.xdg-user-dirs-update = {
      enable = true;
      description = "Update XDG user directories";
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = [ "/run/current-system/sw/bin/xdg-user-dirs-update" ];
        #  "${pkgs.coreutils}/bin/mkdir -p %h/Projects"
        #  "${pkgs.bash}/bin/bash -c 'mkdir -p %h/.config && if [ -f %h/.config/user-dirs.dirs ]; then if ! grep -q XDG_PROJECTS_DIR %h/.config/user-dirs.dirs; then echo \"XDG_PROJECTS_DIR=\\\"\\$HOME/Projects\\\"\" >> %h/.config/user-dirs.dirs; fi; fi'"
        #];
      };
    };

    xdg = {
      icons.enable = true;
      mime.enable = true;
      terminal-exec = {
        enable = true;
        settings = {
          COSMIC = [
            "Alacritty.desktop"
            "com.mitchellh.ghostty.desktop"
            "com.system76.CosmicTerm.desktop"
          ];
          default = [ "Alacritty.desktop" "com.mitchellh.ghostty.desktop" ];
        };
      };
    };
  };
}
