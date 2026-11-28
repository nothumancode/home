{
  # Workstation services and shell helpers that are not worth their size in a sandbox.
  services.cns = {
    enable = true;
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
