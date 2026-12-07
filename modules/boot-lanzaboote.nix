# Lanzaboote bootloader: Secure Boot + TPM2 measured boot via UKI (systemd-stub)
# Source: https://github.com/nix-community/lanzaboote
# Useful commands:
# sbctl status
# sudo sbctl verify
# sudo bootctl status
# efi-readvar -v PK
# efi-readvar -v KEK
# efi-readvar -v db
# efi-readvar -v dbx
# tpm2_pcrread
# tpm2_getekcertificate
# systemd-analyze pcrs
# /run/current-system/systemd/lib/systemd/systemd-pcrlock is-supported
# ls -la /var/lib/systemd/pcrlock.json
# sudo tpm2_eventlog /sys/kernel/security/tpm0/binary_bios_measurements | grep -A3 -i "PCR 0\|PCR 7\|dbx\|SecureBoot"

{ config, lib, pkgs, ... }:

let
  # Shared lanzaboote source and lzbt package (also embedded in the installer ISO).
  # Plain import, NOT pkgs.callPackage: the `imports` below force this binding
  # while the module is still being loaded, and referencing the `pkgs` module
  # argument there causes an infinite recursion (pkgs comes from
  # config._module.args, which requires config).
  lanzaboote = import ../pkgs/lanzaboote { };
in {
  imports = [ lanzaboote.nixosModule ];

  options = {
    curios.bootefi.lanzaboote = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description =
          "Enable Lanzaboote bootloader (Secure Boot + TPM2 measured boot via UKI).";
      };
      pkiBundle = lib.mkOption {
        type = lib.types.path;
        default = "/var/lib/sbctl";
        description =
          "Path to the PKI bundle for Secure Boot keys (must match sbctl keydir).";
      };
      includeFirmwareBuiltinKeys = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description =
          "Enroll firmware built-in keys alongside Microsoft keys during Secure Boot key enrollment.";
      };
      includeMicrosoftKeys = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description =
          "Enroll Microsoft keys during Secure Boot key enrollment.";
      };
    };
  };

  config = lib.mkMerge [
    {
      # Lanzaboote replaces the EFI bootloader and is only applied when
      # curios.bootefi.enable is also true (see the mkIf below): without it,
      # no bootloader would be configured at all, so fail early instead of
      # silently ignoring curios.bootefi.lanzaboote.enable.
      assertions = [{
        assertion = !config.curios.bootefi.lanzaboote.enable
          || config.curios.bootefi.enable;
        message =
          "curios.bootefi.lanzaboote.enable = true requires curios.bootefi.enable = true (Lanzaboote replaces the systemd-boot EFI bootloader and cannot be enabled on its own).";
      }];
    }
    (lib.mkIf (config.curios.bootefi.enable
      && config.curios.bootefi.lanzaboote.enable) {
        boot = {
          lanzaboote = {
            enable = true;
            # Allow unsigned install during nixos-install (keys don't exist yet).
            # Keys will be generated and enrolled on first boot.
            allowUnsigned = builtins.pathExists "/mnt/etc/nixos";
            autoGenerateKeys.enable = true;
            autoEnrollKeys = {
              enable = true;
              autoReboot = true; # Reboot to enroll keys in firmware
              includeFirmwareBuiltinKeys =
                config.curios.bootefi.lanzaboote.includeFirmwareBuiltinKeys;
              includeMicrosoftKeys =
                config.curios.bootefi.lanzaboote.includeMicrosoftKeys;
            };
            inherit (config.curios.bootefi.lanzaboote) pkiBundle;
            configurationLimit = 4;
            measuredBoot = {
              enable = true;
              # PCR 0 = firmware code, 4 = bootloader, 7 = Secure Boot state
              # PCR 1,2,3 may be flaky on some hardware
              pcrs = [ 0 4 7 ];
            };
            # Provide lzbt package from lanzaboote sources (no overlay in v1.2.0)
            inherit (lanzaboote) package;
          };

          # Lanzaboote replaces both systemd-boot and Limine
          loader = {
            systemd-boot.enable = lib.mkForce false;
            limine.enable = lib.mkForce false;
          };
        };

        # fwupd for updating UEFI db with latest Microsoft certificates (real hardware).
        # Usage: sudo fwupdmgr refresh && sudo fwupdmgr update
        environment.systemPackages = [ pkgs.fwupd ];
      })
  ];
}
