# Imports every other configurations files from here.
# webapp-*.nix and desktop-*.nix are imported in different nix files.

{ ... }: {
  imports = [
    ./ai.nix
    ./basics.nix
    ./browsers.nix
    ./crypto.nix
    ./devops.nix
    ./engineering.nix
    ./gaming.nix
    ./office.nix
    ./studio.nix
  ];
}
