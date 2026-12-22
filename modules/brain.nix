{ inputs, pkgs, ... }:
let
  brain = inputs.brain.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  programs.brain = {
    enable = true;
    # Nix's Cargo hook makes rusqlite use system SQLite instead of its bundled copy.
    package = brain.overrideAttrs (old: {
      nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.pkg-config ];
      buildInputs = (old.buildInputs or [ ]) ++ [ pkgs.sqlite ];
    });
    installHooks = true;
  };
}
