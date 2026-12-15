# Basic desktop applications.

{ config, lib, pkgs, ... }:

let curiosDocsWebapp = import ./webapp-curios-docs.nix { inherit pkgs lib; };
in {
  # Declare options
  options = {
    curios.desktop = {
      basics.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description =
          "REQUIRED - CuriOS desktop applications: Brave, Bitwarden, Yubikey...";
      };
      appImage.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enabling Linux AppImage support.";
      };
      vpn = {
        proton = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "ProtonVPN GUI";
          };
          # App autostart example: It copy the desktop file from the package $package/share/applications/$srcPrefix$name.desktop
          # to $out/etc/xdg/autostart/$name.desktop so the app will be launched on user graphical session opening.
          # See: https://github.com/NixOS/nixpkgs/blob/master/pkgs/build-support/make-startupitem/default.nix
          autoStart = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Whether ProtonVPN should started automatically on user desktop login.";
            example = false;
          };
        };
        tailscale = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "TailScale VPN";
          };
          useRoutingFeatures = lib.mkOption {
            type = lib.types.enum [ "none" "client" "server" "both" ];
            default = "none";
            example = "server";
          };
        };
        mullvad.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Mullvad VPN GUI";
        };
      };
      ai = {
        chatgpt.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "ChatGPT web app.";
        };
        claude.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Claude web app.";
        };
        cursor.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Cursor AI-assisted IDE - desktop app and CLI.";
        };
        gemini.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Google Gemini web app.";
        };
        grok.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Grok web app.";
        };
        lmstudio = {
          enable = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "LM Studio - Local AI on your computer.";
          };
          bionic = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "LM Studio Bionic - Local AI agent for open models.";
          };
        };
        mistral.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Mistral Vibe web app.";
        };
        windsurf.enable = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "DEPRECATED";
        };
      };
      chat = {
        discord.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Discord desktop app.";
        };
        signal.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Signal.org desktop app.";
        };
        teamspeak.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "TeamSpeak6 desktop app.";
        };
        telegram.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Telegram messenger desktop app.";
        };
        whatsapp.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "WhatsApp web app.";
        };
      };
      music = {
        strawberry.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Music player and music collection organizer.";
        };
        spotify.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Play music from the Spotify music service.";
        };
      };
      utility = {
        bitwarden.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Bitwarden password manager.";
        };
        flameshot.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Flameshot screenshot tool.";
        };
        hex.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Hex - Local voice dictation app.";
        };
        keepassxc.enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "KeePassXC password manager.";
        };
        localsend.enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description =
            "LocalSend - Cross-platform file sharing on your local network.";
        };
        # DEPRECATED: replaced by `hex` (pkgs.anomaly-hex). Options kept so
        # existing modules.json files keep evaluating; they no longer do anything.
        voxtype = {
          enable = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "DEPRECATED";
          };
          audiofeedback = {
            enable = lib.mkOption {
              type = lib.types.nullOr lib.types.bool;
              default = null;
              description = "DEPRECATED";
            };
            volume = lib.mkOption {
              type = lib.types.numbers.between 0.0 1.0;
              default = 0.3;
              description = "DEPRECATED";
            };
          };
          model = lib.mkOption {
            type = lib.types.enum [ "tiny" "base" "medium" "large-v3" ];
            default = "base";
            description = "DEPRECATED";
          };
          notifications = lib.mkOption {
            type = lib.types.nullOr lib.types.bool;
            default = null;
            description = "DEPRECATED";
          };
        };
      };
    };
  };

  # Declare configuration
  config = lib.mkIf config.curios.desktop.basics.enable {
    environment = {
      systemPackages = [
        pkgs.caligula
        curiosDocsWebapp

        # alacritty-theme
        pkgs.tmux

        # 3rd party apps
        pkgs.ffmpeg_6-full
        pkgs.gparted
        pkgs.libsecret
        pkgs.polkit_gnome
        pkgs.procs
        pkgs.tldr
        pkgs.yubioath-flutter
      ] ++ lib.optionals config.curios.desktop.vpn.proton.enable [
        pkgs.proton-vpn
        (lib.mkIf config.curios.desktop.vpn.proton.autoStart
          (pkgs.makeAutostartItem {
            name = "proton.vpn.app.gtk";
            package = pkgs.proton-vpn;
            appendExtraArgs = [ "--start-minimized" ];
          }))
      ] ++ lib.optionals config.curios.desktop.ai.chatgpt.enable
        [ (import ./webapp-chatgpt.nix) ]
        ++ lib.optionals config.curios.desktop.ai.claude.enable
        [ (import ./webapp-claude.nix) ]
        ++ lib.optionals config.curios.desktop.ai.cursor.enable [
          pkgs.cursor-cli
          pkgs.code-cursor
        ] ++ lib.optionals config.curios.desktop.ai.gemini.enable
        [ (import ./webapp-gemini.nix) ]
        ++ lib.optionals config.curios.desktop.ai.grok.enable
        [ (import ./webapp-grok.nix) ] ++ lib.optionals
        (config.curios.desktop.ai.lmstudio.enable
          && config.curios.platform.amd64.enable) [ pkgs.lmstudio ]
        ++ lib.optionals (config.curios.desktop.ai.lmstudio.bionic
          && config.curios.platform.amd64.enable) [ pkgs.lmstudio-bionic ]
        ++ lib.optionals config.curios.desktop.ai.mistral.enable
        [ (import ./webapp-mistral.nix) ]
        ++ lib.optionals
        (config.curios.desktop.chat.discord.enable
          && config.curios.platform.amd64.enable) [ pkgs.discord ]
        ++ lib.optionals config.curios.desktop.chat.signal.enable
        [ pkgs.signal-desktop ] ++ lib.optionals
        (config.curios.desktop.chat.teamspeak.enable
          && config.curios.platform.amd64.enable) [ pkgs.teamspeak6-client ]
        ++ lib.optionals config.curios.desktop.chat.telegram.enable
        [ pkgs.telegram-desktop ]
        ++ lib.optionals config.curios.desktop.chat.whatsapp.enable
        [ (import ./webapp-whatsapp.nix) ]
        ++ lib.optionals config.curios.desktop.music.strawberry.enable
        [ pkgs.strawberry ] ++ lib.optionals
        (config.curios.desktop.music.spotify.enable
          && config.curios.platform.amd64.enable) [ pkgs.spotify ]
        ++ lib.optionals config.curios.desktop.utility.bitwarden.enable
        [ pkgs.bitwarden-desktop ]
        ++ lib.optionals config.curios.desktop.utility.keepassxc.enable
        [ pkgs.keepassxc ]
        ++ lib.optionals config.curios.desktop.utility.flameshot.enable
        [ pkgs.flameshot ]
        ++ lib.optionals config.curios.desktop.utility.hex.enable [
          pkgs.anomaly-hex
          # Hex's own XDG autostart entry (launch at login) execs the *unwrapped*
          # binary (.hex-wrapped), so the nixpkgs wrapper's PATH is not applied
          # at login. Ship wtype system-wide so Hex always finds it on PATH and
          # uses the virtual-keyboard paste path instead of the RemoteDesktop
          # portal (keyboard-permission popup on COSMIC; its single-use restore
          # token also broke paste after reboot). wl-clipboard/curl/ffmpeg are
          # already system-wide.
          pkgs.wtype
        ];
    };

    services = {
      # Tailscale VPN - See https://wiki.nixos.org/wiki/Tailscale
      # Configure it it with `sudo tailscale up`
      # To add more options, see: https://search.nixos.org/options?show=services.tailscale
      # To allow current user to manage tailscale daemon: `sudo tailscale set --operator=$USER`
      # To launch the systray app on startup: `tailscale configure systray --enable-startup=systemd`
      tailscale = {
        enable = lib.mkDefault config.curios.desktop.vpn.tailscale.enable;
        permitCertUid = null;
        useRoutingFeatures =
          lib.mkDefault config.curios.desktop.vpn.tailscale.useRoutingFeatures;
      };
      # Mullvad VPN
      # nixos-unstable split the daemon out of pkgs.mullvad-vpn (GUI-only now),
      # so don't override `package`: module defaults are pkgs.mullvad (daemon/CLI)
      # and, with gui.enable, pkgs.mullvad-vpn (GUI).
      mullvad-vpn = {
        enable = lib.mkDefault config.curios.desktop.vpn.mullvad.enable;
        gui.enable = lib.mkDefault config.curios.desktop.vpn.mullvad.enable;
      };
    };

    # systemd
    systemd = {
      user = {
        # Start polkit_gnome as a systemd service
        services.polkit-gnome-authentication-agent-1 = {
          description = "polkit-gnome-authentication-agent-1";
          wantedBy = [ "graphical-session.target" ];
          wants = [ "graphical-session.target" ];
          after = [ "graphical-session.target" ];
          serviceConfig = {
            Type = "simple";
            ExecStart =
              "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
            Restart = "on-failure";
            RestartSec = 1;
            TimeoutStopSec = 10;
          };
        };
      };
    };

    programs = {
      # Enabling Linux AppImage
      appimage.enable = lib.mkDefault config.curios.desktop.appImage.enable;
      appimage.binfmt = lib.mkDefault config.curios.desktop.appImage.enable;
      localsend = {
        enable = lib.mkDefault config.curios.desktop.utility.localsend.enable;
      };
    };
  };
}
