# Lanzaboote (Secure Boot bootloader) source, NixOS module and lzbt package.
# Shared between modules/boot-lanzaboote.nix and iso/iso-installer.nix so the
# installer ISO embeds the exact lzbt binary the target system needs when
# Secure Boot is enabled during nixos-install (lzbt is not in any binary
# cache, it would otherwise be compiled from source on the target).
# Source: https://github.com/nix-community/lanzaboote

_:
let
  src = builtins.fetchTarball {
    url =
      "https://github.com/nix-community/lanzaboote/archive/refs/tags/v1.2.0.tar.gz";
    sha256 = "0syvqpi77ia1vd189658g53mqjgw7i39zym2r0g7asdjkrz0mgmj";
  };
  # Import lanzaboote's default.nix which exposes nixosModules and packages (lzbt)
  lanzaboote = import "${src}/default.nix" { };
in
{
  inherit src;
  nixosModule = lanzaboote.nixosModules.lanzaboote;
  package = lanzaboote.packages.lzbt;
}
