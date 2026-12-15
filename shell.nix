{ pkgs ? import <nixpkgs> { } }:

pkgs.mkShell {
  nativeBuildInputs = with pkgs; [
    # For curios-install
    git
    gum
    jq
    mkpasswd
    parted
    terminaltexteffects
    # For justfile
    statix
    shellcheck
    fd
    just
    git
    gh
    sbomnix
    openssh # ssh-keygen -Y sign/verify (>= 10.6: mldsa44-ed25519 post-quantum hybrid) for `just sign-iso`
  ];
}
