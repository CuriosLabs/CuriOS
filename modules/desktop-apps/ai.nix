# AI desktop applications: web app shortcuts (ChatGPT, Claude, Gemini, Grok,
# Mistral) and AI tools (LM Studio, OpenCode, T3 Code, CLI coding agents).

{ config, lib, pkgs, ... }:

let
  # opencode / opencode-desktop are taken from nixpkgs-unstable (pinned commit)
  # instead of the current NixOS channel, so they track upstream releases
  # faster. See modules/nixpkgs-unstable.nix.
  pkgs-unstable = import ../nixpkgs-unstable.nix { inherit config; };
in {
  # Declare options
  options = {
    curios.desktop.ai = {
      chatgpt = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "ChatGPT web app.";
        };
        desktop = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "OpenAI ChatGPT Desktop app";
        };
        codex = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "OpenAI Codex - CLI coding agent (codex).";
        };
      };
      claude = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Claude web app.";
        };
        code = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Claude Code - agentic coding tool in the terminal.";
        };
      };
      cursor.enable = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "DEPRECATED";
      };
      gemini.enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Google Gemini web app.";
      };
      grok = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Grok web app.";
        };
        build = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Grok Build - xAI command-line coding agent (grok).";
        };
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
      mistral = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Mistral Vibe web app.";
        };
        vibe = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Mistral Vibe - CLI coding agent (vibe).";
        };
      };
      opencode = {
        desktop = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "OpenCode Desktop app";
        };
        tui = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "OpenCode AI coding agent for the terminal";
        };
      };
      t3code.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "T3 Code - minimal web GUI for coding agents.";
      };
      windsurf.enable = lib.mkOption {
        type = lib.types.nullOr lib.types.bool;
        default = null;
        description = "DEPRECATED";
      };
    };
  };

  # Declare configuration
  # AI apps belong to the required "basics" desktop set, so they stay gated on basics.enable.
  config = lib.mkIf config.curios.desktop.basics.enable {
    environment.systemPackages =
      lib.optionals config.curios.desktop.ai.chatgpt.enable
      [ (import ./webapp-chatgpt.nix) ]
      ++ lib.optionals config.curios.desktop.ai.chatgpt.desktop [ pkgs.chatgpt ]
      ++ lib.optionals config.curios.desktop.ai.chatgpt.codex [ pkgs.codex ]
      ++ lib.optionals config.curios.desktop.ai.claude.enable
      [ (import ./webapp-claude.nix) ]
      ++ lib.optionals config.curios.desktop.ai.claude.code [ pkgs.claude-code ]
      ++ lib.optionals config.curios.desktop.ai.gemini.enable
      [ (import ./webapp-gemini.nix) ]
      ++ lib.optionals config.curios.desktop.ai.grok.enable
      [ (import ./webapp-grok.nix) ]
      ++ lib.optionals config.curios.desktop.ai.grok.build [ pkgs.grok-build ]
      ++ lib.optionals (config.curios.desktop.ai.lmstudio.enable
        && config.curios.platform.amd64.enable) [ pkgs.lmstudio ]
      ++ lib.optionals (config.curios.desktop.ai.lmstudio.bionic
        && config.curios.platform.amd64.enable) [ pkgs.lmstudio-bionic ]
      ++ lib.optionals config.curios.desktop.ai.mistral.enable
      [ (import ./webapp-mistral.nix) ]
      ++ lib.optionals config.curios.desktop.ai.mistral.vibe
      [ pkgs.mistral-vibe ]
      ++ lib.optionals config.curios.desktop.ai.opencode.desktop
      [ pkgs-unstable.opencode-desktop ]
      ++ lib.optionals config.curios.desktop.ai.opencode.tui [
        pkgs-unstable.opencode
        (import ./desktop-opencode-tui.nix)
      ] ++ lib.optionals config.curios.desktop.ai.t3code.enable [ pkgs.t3code ];
  };
}
