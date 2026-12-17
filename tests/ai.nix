# tests/ai-all-options.nix
# This is a comprehensive test that enables every option in the 'ai.nix' module
# to ensure they can all be installed in the same system without conflict.
# See: https://nlewo.github.io/nixos-manual-sphinx/development/writing-nixos-tests.xml.html
# See: https://wiki.nixos.org/wiki/NixOS_VM_tests

import <nixpkgs/nixos/tests/make-test-python.nix> {
  name = "curios-ai-all-options-test";

  nodes.machine = { config, pkgs, ... }: {
    imports = [
      ../modules/desktop-apps/ai.nix
      ../modules/desktop-apps/basics.nix
      ../modules/platforms/default.nix
    ];

    # Enable all options from the 'ai.nix' module.
    # basics.enable is required because the ai.nix module is gated on it.
    config = {
      system.stateVersion = "26.11";
      nixpkgs.config.allowUnfree = true;
      time.timeZone = "UTC";

      curios.desktop = {
        basics.enable = true;

        # AI Apps
        ai = {
          chatgpt = {
            enable = true;
            desktop = true;
            codex = true;
          };
          claude = {
            enable = true;
            code = true;
          };
          gemini.enable = true;
          grok = {
            enable = true;
            build = true;
          };
          lmstudio = {
            enable = true;
            bionic = true;
          };
          mistral = {
            enable = true;
            vibe = true;
          };
          opencode = {
            desktop = true;
            tui = true;
          };
          t3code.enable = true;
        };
      };
    };
  };

  # Test script to verify all corresponding packages are installed and available.
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")

    # Helper function to check if a command exists in the PATH
    def check_which(pkg_name: str):
        machine.succeed(f"which {pkg_name}")

    # Helper function to check for webapp .desktop files
    def check_webapp(app_name: str):
        # Webapps are installed as .desktop files in the system's application directory
        machine.succeed(f"test -f /run/current-system/sw/share/applications/{app_name}.desktop")

    with subtest("check-ai-apps"):
        check_webapp("com.chatgpt")
        check_which("chatgpt") # ChatGPT desktop app
        check_which("codex") # OpenAI Codex CLI
        check_webapp("ai.claude.chats")
        check_which("claude") # Claude Code CLI
        check_webapp("com.google.gemini")
        check_webapp("ai.x.grok")
        check_which("grok") # grok-build CLI
        check_which("lm-studio")
        check_which("lms") # LM Studio CLI
        check_which("bionic")
        check_webapp("ai.mistral.chat")
        check_which("vibe") # Mistral Vibe CLI
        check_which("opencode-desktop") # OpenCode desktop app
        check_which("opencode") # OpenCode TUI agent
        check_which("t3code-desktop") # T3 Code web GUI
  '';
}
