# Web browsers desktop applications.

{ config, lib, pkgs, ... }:

{
  # Declare options
  options = {
    curios.desktop.browser = {
      brave = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Brave privacy-oriented Web Browser";
        };
        extensions = {
          bitwarden = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Bitwarden extension for Brave browser";
          };
        };
        policies = {
          enterprise = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Disable Brave password manager, payment autofill, browser sign-in and profile sync.";
          };
          extra = lib.mkOption {
            type = lib.types.bool;
            default = true;
            description =
              "Disable Brave rewards, crypto wallets and web discovery.";
          };
          remoteDebugging = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Allow external apps to request full control of this browser. Used by AI agents.";
          };
        };
        policy-enterprise = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "DEPRECATED";
        };
        remoteDebuggingAllowed = lib.mkOption {
          type = lib.types.nullOr lib.types.bool;
          default = null;
          description = "DEPRECATED";
        };
      };
      chromium = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Ungoogled Chromium Web Browser";
        };
        extensions = {
          bitwarden = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Bitwarden extension for Chromium browser";
          };
        };
        policies = {
          enterprise = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Disable Chromium password manager, payment autofill, browser sign-in, profile sync and metrics reporting.";
          };
          remoteDebugging = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Allow external apps to request full control of this browser. Used by AI agents.";
          };
        };
      };
      firefox = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = false;
          description = "Mozilla Firefox Web Browser";
        };
        extensions = {
          bitwarden = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description = "Bitwarden extension for Firefox browser";
          };
        };
        policies = {
          # See: https://firefox-admin-docs.mozilla.org/reference/policies/
          enterprise = lib.mkOption {
            type = lib.types.bool;
            default = false;
            description =
              "Disable Firefox password manager, address/payment autofill, Firefox Accounts (sign-in/sync), form history and telemetry.";
          };
        };
      };
      librewolf.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Fork of Firefox Web Browser";
      };
      vivaldi.enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Vivaldi Web Browser";
      };
    };
  };

  # Declare configuration
  # Browsers are part of the "basics" desktop apps: they are only installed
  # when curios.desktop.basics.enable is true.
  config = lib.mkIf config.curios.desktop.basics.enable {
    # Brave ANGLE libs ship without RUNPATH. GPU sandbox drops LD_LIBRARY_PATH,
    # so ANGLE cannot dlopen libEGL.so.1 / libvulkan.so.1 → WebGL disabled with
    # "GPU access is disabled due to frequent crashes". Same fix as nixpkgs
    # Chromium: patchelf RPATH onto ANGLE + replace bundled vulkan-loader.
    nixpkgs.overlays = lib.mkIf config.curios.desktop.browser.brave.enable [
      (final: prev: {
        brave = prev.brave.overrideAttrs (old: {
          postFixup = (old.postFixup or "") + ''
            braveLib=$out/opt/brave.com/brave
            glRpath=${lib.makeLibraryPath [ final.libGL final.vulkan-loader ]}
            for f in "$braveLib/brave" "$braveLib/libEGL.so" "$braveLib/libGLESv2.so"; do
              if [ -f "$f" ]; then
                oldRpath=$(patchelf --print-rpath "$f" 2>/dev/null || true)
                if [ -n "$oldRpath" ]; then
                  patchelf --set-rpath "$glRpath:$oldRpath" "$f"
                else
                  patchelf --set-rpath "$glRpath" "$f"
                fi
              fi
            done
            if [ -e "$braveLib/libvulkan.so.1" ]; then
              rm -f "$braveLib/libvulkan.so.1"
              ln -s ${
                lib.getLib final.vulkan-loader
              }/lib/libvulkan.so.1 "$braveLib/libvulkan.so.1"
            fi
          '';
        });
      })
    ];

    environment.systemPackages =
      lib.optionals config.curios.desktop.browser.chromium.enable
      [ pkgs.ungoogled-chromium ]
      ++ lib.optionals config.curios.desktop.browser.librewolf.enable
      [ pkgs.librewolf ]
      ++ lib.optionals config.curios.desktop.browser.vivaldi.enable
      [ pkgs.vivaldi ];

    # Browsers are managed through the nixpkgs modules (programs.*) instead of
    # raw environment.etc files. Brave's `package` defaults to pkgs.brave,
    # so the overlay above (ANGLE/Vulkan RPATH fix) still applies.
    # Note: programs.chromium.enable only writes /etc policy files in this
    # nixpkgs version, it does NOT install the browser package, so
    # pkgs.ungoogled-chromium stays in environment.systemPackages above.
    programs = {
      # Brave policies are written as JSON to /etc/brave/policies/managed/
      # extra.json by the nixpkgs module (merged by Brave with the other
      # managed/*.json files, e.g. themes.json from curios-install).
      # See: https://support.brave.app/hc/en-us/articles/360039248271-Group-Policy
      # https://chromeenterprise.google/policies/
      # TODO: GPO to consider: DownloadRestrictions, ExtensionInstallAllowlist
      # DefaultNotificationsSetting, BraveAIChatEnabled, BraveNewsDisabled,
      # BravePlaylistEnabled, BraveTalkDisabled, EmailAliasesEnabled
      brave = {
        enable = lib.mkDefault config.curios.desktop.browser.brave.enable;
        policies =
          lib.optionalAttrs config.curios.desktop.browser.brave.policies.extra {
            BraveRewardsDisabled = true;
            BraveWalletDisabled = true;
            BraveWebDiscoveryEnabled = false;
          } // lib.optionalAttrs
          config.curios.desktop.browser.brave.policies.enterprise {
            AutofillAddressEnabled = false;
            AutofillCreditCardEnabled = false;
            BraveP3AEnabled = false;
            BrowserAddPersonEnabled = false;
            BrowserSignin = 0;
            ImportAutofillFormData = false;
            ImportSavedPasswords = false;
            PasswordManagerEnabled = false;
            PasswordManagerPasskeysEnabled = false;
            PasswordSharingEnabled = false;
            PaymentMethodQueryEnabled = false;
            SyncDisabled = true;
          } // lib.optionalAttrs
          config.curios.desktop.browser.brave.policies.remoteDebugging {
            RemoteDebuggingAllowed = true;
          };
        # Force-installed extensions (Chrome Web Store IDs), written to
        # /etc/brave/policies/managed/default.json by the nixpkgs module.
        # Bitwarden: https://chromewebstore.google.com/detail/nngceckbapebfimnlniiiahkandclblb
        extensions =
          lib.mkIf config.curios.desktop.browser.brave.extensions.bitwarden
          [ "nngceckbapebfimnlniiiahkandclblb" ];
      };

      # Chromium policies go to /etc/chromium/policies/managed/ (read by
      # Chromium-based browsers on Linux) and are mirrored by the nixpkgs
      # module to /etc/opt/chrome/ and /etc/brave/ — the /etc/brave copies
      # are overridden below.
      # Chrome Enterprise policies; Brave-specific ones (BraveRewardsDisabled,
      # BraveWalletDisabled, BraveWebDiscoveryEnabled) are intentionally
      # excluded; BraveP3AEnabled maps to Chrome's MetricsReportingEnabled.
      # See: https://chromeenterprise.google/policies/
      chromium = {
        enable = lib.mkDefault config.curios.desktop.browser.chromium.enable;
        # Force-installed extensions (Chrome Web Store IDs), written to
        # /etc/chromium/policies/managed/default.json by the nixpkgs module.
        extensions =
          lib.mkIf config.curios.desktop.browser.chromium.extensions.bitwarden
          [ "nngceckbapebfimnlniiiahkandclblb" ];
        extraOpts = lib.optionalAttrs
          config.curios.desktop.browser.chromium.policies.enterprise {
            AutofillAddressEnabled = false;
            AutofillCreditCardEnabled = false;
            MetricsReportingEnabled = false;
            BrowserAddPersonEnabled = false;
            BrowserSignin = 0;
            ImportAutofillFormData = false;
            ImportSavedPasswords = false;
            PasswordManagerEnabled = false;
            PasswordManagerPasskeysEnabled = false;
            PasswordSharingEnabled = false;
            PaymentMethodQueryEnabled = false;
            SyncDisabled = true;
          } // lib.optionalAttrs
          config.curios.desktop.browser.chromium.policies.remoteDebugging {
            RemoteDebuggingAllowed = true;
          };
      };

      # Firefox: programs.firefox.enable installs the (wrapped) package and the
      # policies are written as JSON to /etc/firefox/policies/policies.json.
      # Policy names follow Mozilla's enterprise policy reference:
      # https://firefox-admin-docs.mozilla.org/reference/policies/
      firefox = {
        enable = lib.mkDefault config.curios.desktop.browser.firefox.enable;
        policies = lib.optionalAttrs
          config.curios.desktop.browser.firefox.policies.enterprise {
            # Chrome: PasswordManagerEnabled / PasswordManagerPasskeysEnabled
            PasswordManagerEnabled = false;
            OfferToSaveLogins = false;
            DisablePasswordReveal = true;
            # Chrome: AutofillAddressEnabled
            AutofillAddressEnabled = false;
            # Chrome: AutofillCreditCardEnabled / PaymentMethodQueryEnabled
            AutofillCreditCardEnabled = false;
            # Chrome: BrowserSignin=0 / SyncDisabled
            DisableFirefoxAccounts = true;
            # Chrome: ImportAutofillFormData (form data saving)
            DisableFormHistory = true;
            # Chrome: MetricsReportingEnabled (BraveP3AEnabled for Brave)
            DisableTelemetry = true;
          }
          # Extensions are force-installed via the ExtensionSettings policy
          # (Bitwarden AMO add-on ID). install_url is optional since
          # Firefox 153 for AMO-hosted extensions, kept for older versions.
          // lib.optionalAttrs
          config.curios.desktop.browser.firefox.extensions.bitwarden {
            ExtensionSettings."{446900e4-71c2-419f-a6a7-df9c6e268b60}" = {
              installation_mode = "force_installed";
              install_url =
                "https://addons.mozilla.org/firefox/downloads/latest/bitwarden-password-manager/latest.xpi";
            };
          };
      };
    };

    # The nixpkgs programs.chromium module mirrors its extraOpts/extensions into
    # /etc/brave/policies/managed/*.json as well. If programs.brave defines the
    # same files too, environment.etc concatenates both texts (types.lines
    # merge) producing invalid JSON. Force those two files to the
    # programs.brave values so /etc/brave only ever contains Brave policies.
    environment.etc = {
      "brave/policies/managed/extra.json".text =
        lib.mkForce (builtins.toJSON config.programs.brave.policies);
      "brave/policies/managed/default.json".text = lib.mkForce (builtins.toJSON
        (lib.filterAttrs (_: v: v != null) {
          ExtensionInstallForcelist = config.programs.brave.extensions;
        }));
    };
  };
}
