# Shared nixpkgs-unstable package set, pinned to a specific commit of the
# nixpkgs-unstable branch. Used by modules that need packages newer than the
# current NixOS channel (e.g. opencode in modules/desktop-apps/ai.nix).
#
# A commit URL is used instead of the channel tarball
# (https://channels.nixos.org/nixpkgs-unstable/nixexprs.tar.xz) because the
# channel archive changes hash on every advance, which would break evaluation.
#
# To bump the pin, run: nix-shell shell.nix --run "just nixpkgs-unstable-update"
# or manually:
#   rev=$(curl -s https://api.github.com/repos/NixOS/nixpkgs/commits/nixpkgs-unstable | grep -m1 '"sha"' | cut -d'"' -f4)
#   nix-prefetch-url --unpack --type sha256 "https://github.com/NixOS/nixpkgs/archive/$rev.tar.gz"
# then update url and sha256 below.

{ config }:

let
  src = builtins.fetchTarball {
    url = "https://github.com/NixOS/nixpkgs/archive/1e69be93f90631933f1b6cb823bc985c152d2575.tar.gz";
    sha256 = "1l2gfhv0j1fcfld8yclkp2qcq177v03li37rljv1gww4gyz4zk0w";
  };
in
import src {
  # Reuse the system nixpkgs config (allowUnfree, ...) and the target platform
  # so this package set behaves like the channel one. See configuration.nix.
  inherit (config.nixpkgs) config hostPlatform;
}
