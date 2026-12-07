# tests/gaming-all-options.nix
# This is a test that enables every option in the 'gaming.nix' module
# to ensure they can all be installed and configured correctly.
# See: https://nlewo.github.io/nixos-manual-sphinx/development/writing-nixos-tests.xml.html
# See: https://wiki.nixos.org/wiki/NixOS_VM_tests

import <nixpkgs/nixos/tests/make-test-python.nix> {
  name = "curios-gaming-all-options-test";

  nodes.machine = { config, pkgs, ... }: {
    imports = [ ../modules/desktop-apps/gaming.nix ../modules/boot-efi.nix ];

    # Enable all options from the 'gaming.nix' module.
    config = {
      system.stateVersion = "26.11";
      # The module already forces this, but we're explicit.
      nixpkgs.config.allowUnfree = true;
      time.timeZone = "UTC";

      # Enable the gaming module and all its sub-options
      curios.desktop.gaming = {
        enable = true;
        heroic.enable = true;
        retroarchFree.enable = true;
        steam = {
          enable = true;
          bigpicture.autoStart = true;
        };
      };
    };
  };

  # Test script to verify all corresponding packages are installed and services are running.
  testScript = ''
    start_all()
    # Wait for the system to be fully booted
    machine.wait_for_unit("multi-user.target")

    # Helper function to check if a command exists in the PATH
    def check_which(pkg_name: str):
        machine.succeed(f"which {pkg_name}")

    with subtest("check-gaming-executables"):
        check_which("steam")
        check_which("heroic")
        check_which("retroarch")
        check_which("gamemoderun")
        check_which("steam-run")
        check_which("input-remapper-gtk")

    with subtest("check-retroarch-cores-installed"):
        # retroarch-free must ship actual libretro cores in its cores directory
        # (regression test: pkgs.retroarch bare wrapper ships an empty cores dir)
        machine.succeed("test $(ls /run/current-system/sw/lib/retroarch/cores/*_libretro.so | wc -l) -gt 0")
        machine.succeed("ls /run/current-system/sw/lib/retroarch/cores/ | grep -q fceumm")

    with subtest("check-steam-bigpicture-autostart"):
        # The makeAutostartItem creates a desktop file in /etc/xdg/autostart
        machine.succeed("test -f /run/current-system/sw/etc/xdg/autostart/steam.desktop")
        # Verify the content of the autostart file to ensure --bigpicture is present
        machine.succeed("grep -q 'steam.*--bigpicture' /run/current-system/sw/etc/xdg/autostart/steam.desktop")
  '';
}
