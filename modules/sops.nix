{
  config,
  pkgs,
  inputs,
  ...
}:
{
  imports = [ inputs.sops-nix.homeManagerModules.sops ];
  home.packages = [
    pkgs.sops
  ];

  home.sessionVariables.SOPS_AGE_KEY_FILE = config.sops.age.keyFile;

  sops = {
    defaultSopsFile = ../secrets.yaml;
    age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";
    secrets.example = { };
  };
}
