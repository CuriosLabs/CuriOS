# tests/devops-all-options.nix
# This is a comprehensive test that enables every option in the 'devops.nix' module
# to ensure they can all be installed in the same system without conflict.
# See: https://nlewo.github.io/nixos-manual-sphinx/development/writing-nixos-tests.xml.html
# See: https://wiki.nixos.org/wiki/NixOS_VM_tests

import <nixpkgs/nixos/tests/make-test-python.nix> {
  name = "curios-devops-all-options-test";

  # Give this test more time, as it installs multiple JetBrains IDEs.

  nodes.machine = { config, pkgs, ... }: {
    imports = [ ../modules/desktop-apps/devops.nix ];

    # Enable all options from the 'devops.nix' and 'system.nix' (languages) modules.
    config = {
      system.stateVersion = "26.11";
      # Allow unfree packages for JetBrains IDEs etc.
      nixpkgs.config.allowUnfree = true;
      #nixpkgs.config.permittedInsecurePackages = [ "electron-41.10.7" ];
      time.timeZone = "UTC";

      curios.desktop.devops = {
        enable = true;
        cli = {
          aws.enable = true;
          gcloud.enable = true;
        };
        cloudflared.enable = true;
        editor = {
          chatgpt.enable = true;
          default.nvim.enable = true;
          go.enable = true;
          java.enable = true;
          python.enable = true;
          rust.enable = true;
          zed.enable = true;
          vscode.enable = true;
        };
        just.enable = true;
        networks.enable = true;
        terminal = {
          alacritty.enable = true;
          ghostty.enable = true;
        };
        tui = {
          claude-code.enable = true;
          herdr.enable = true;
          opencode.enable = true;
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

    with subtest("check-unconditional-devops"):
        check_which("nvim")
        check_which("gh")
        check_which("whois")
        check_which("shellcheck")
        check_which("statix")
        check_which("clang")
        check_which("fd")
        check_which("fzf")
        check_which("lazygit")
        check_which("rg") # ripgrep
        check_which("yq")
        check_which("just")

    with subtest("check-cloudflared"):
        check_which("cloudflared")

    with subtest("check-editors"):
        check_which("chatgpt")
        check_which("goland")
        check_which("idea")
        check_which("pycharm")
        check_which("rust-rover")
        check_which("zeditor")
        check_which("nil")
        check_which("nixd")
        check_which("code") # vscode
        # Check that nvim is the default editor
        machine.succeed("readlink -f $(which vi) | grep -q 'nvim'")
        machine.succeed("readlink -f $(which vim) | grep -q 'nvim'")

    with subtest("check-networks"):
        check_which("nmap")
        check_which("zenmap")
        #check_which("wireshark")
        check_which("remmina")

    with subtest("check-terminals"):
        check_which("alacritty")
        check_which("ghostty")

    with subtest("check-cli"):
        check_which("aws")
        check_which("gcloud")

    with subtest("check-tui"):
        check_which("claude") # claude-code
        check_which("herdr")
        check_which("opencode")
  '';
}
