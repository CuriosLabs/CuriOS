# tests/browsers.nix
# This is a comprehensive test that enables every option in the 'browsers.nix'
# module to ensure they can all be installed in the same system without conflict.
# It also checks the managed policy files written by the nixpkgs
# programs.brave/chromium/firefox modules.
# See: https://nlewo.github.io/nixos-manual-sphinx/development/writing-nixos-tests.xml.html
# See: https://wiki.nixos.org/wiki/NixOS_VM_tests

import <nixpkgs/nixos/tests/make-test-python.nix> {
  name = "curios-browsers-all-options-test";

  nodes.machine = { config, pkgs, ... }: {
    imports = [
      # browsers.nix config is gated on curios.desktop.basics.enable
      ../modules/desktop-apps/basics.nix
      ../modules/desktop-apps/browsers.nix
      ../modules/platforms/default.nix
    ];

    # Enable all options from the 'browsers.nix' module.
    config = {
      system.stateVersion = "26.11";
      nixpkgs.config.allowUnfree = true;
      time.timeZone = "UTC";

      curios.desktop = {
        basics.enable = true;
        browser = {
          brave = {
            enable = true;
            extensions.bitwarden = true;
            policies = {
              enterprise = true;
              extra = true;
              remoteDebugging = true;
            };
          };
          chromium = {
            enable = true;
            extensions.bitwarden = true;
            policies = {
              enterprise = true;
              remoteDebugging = true;
            };
          };
          firefox = {
            enable = true;
            extensions.bitwarden = true;
            policies.enterprise = true;
          };
          librewolf.enable = true;
          vivaldi.enable = true;
        };
      };
    };
  };

  # Test script to verify all browsers are installed and their managed
  # policy files are written to the right places.
  testScript = ''
    start_all()
    machine.wait_for_unit("multi-user.target")

    # Helper function to check if a command exists in the PATH
    def check_which(pkg_name: str):
        machine.succeed(f"which {pkg_name}")

    with subtest("check-browsers"):
        check_which("brave")
        check_which("chromium")
        check_which("firefox")
        check_which("librewolf")
        check_which("vivaldi")

    with subtest("check-brave-policies"):
        # Managed policy files written by the nixpkgs programs.brave module
        machine.succeed("test -f /etc/brave/policies/managed/extra.json")
        machine.succeed("grep -q BraveRewardsDisabled /etc/brave/policies/managed/extra.json")
        machine.succeed("grep -q BraveP3AEnabled /etc/brave/policies/managed/extra.json")
        machine.succeed("grep -q RemoteDebuggingAllowed /etc/brave/policies/managed/extra.json")
        # Chromium policies (MetricsReportingEnabled) must NOT leak into /etc/brave:
        # if both modules wrote the file, environment.etc would concatenate two JSON objects
        machine.fail("grep -q MetricsReportingEnabled /etc/brave/policies/managed/extra.json")
        machine.succeed("test -f /etc/brave/policies/managed/default.json")
        machine.succeed("grep -q nngceckbapebfimnlniiiahkandclblb /etc/brave/policies/managed/default.json")

    with subtest("check-chromium-policies"):
        # Chromium policies land in /etc/chromium/policies/managed, without Brave-specific keys
        machine.succeed("test -f /etc/chromium/policies/managed/extra.json")
        machine.succeed("grep -q SyncDisabled /etc/chromium/policies/managed/extra.json")
        machine.succeed("grep -q MetricsReportingEnabled /etc/chromium/policies/managed/extra.json")
        machine.succeed("grep -q RemoteDebuggingAllowed /etc/chromium/policies/managed/extra.json")
        machine.fail("grep -q Brave /etc/chromium/policies/managed/extra.json")
        machine.succeed("test -f /etc/chromium/policies/managed/default.json")
        machine.succeed("grep -q nngceckbapebfimnlniiiahkandclblb /etc/chromium/policies/managed/default.json")

    with subtest("check-firefox-policies"):
        # Policies written by the nixpkgs programs.firefox module
        machine.succeed("test -f /etc/firefox/policies/policies.json")
        machine.succeed("grep -q PasswordManagerEnabled /etc/firefox/policies/policies.json")
        machine.succeed("grep -q DisableFirefoxAccounts /etc/firefox/policies/policies.json")
        machine.succeed("grep -q DisableTelemetry /etc/firefox/policies/policies.json")
        # Bitwarden force-installed via the ExtensionSettings policy
        machine.succeed("grep -q 446900e4-71c2-419f-a6a7-df9c6e268b60 /etc/firefox/policies/policies.json")
        machine.succeed("grep -q force_installed /etc/firefox/policies/policies.json")
  '';
}
