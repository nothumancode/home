{
  inputs,
  lib,
  pkgs,
  ...
}:

{
  # Workstation services and shell helpers that are not worth their size in a sandbox.
  services.cns = {
    enable = true;
    # One of capnshell's own tests ("a named shell session says whether a command has its
    # terminal") fails in the macOS build sandbox, so its build fails there. Build it
    # without its test phase on macOS until that is fixed in capnshell.
    package = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
      inputs.capnshell.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs {
        doCheck = false;
      }
    );
    environment = {
      NODE_USE_SYSTEM_CA = "1";
      UV_SYSTEM_CERTS = "true";
    };
  };

  programs = {
    # command-not-found names the package for a missing command; `, <cmd>` runs it once.
    nix-index.enable = true;
    nix-index-database.comma.enable = true;
  };
}
