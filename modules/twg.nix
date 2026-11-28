{
  config,
  inputs,
  pkgs,
  dopplerLib,
  ...
}:

{
  firstUse.packages.twg = inputs.twg.packages.${pkgs.stdenv.hostPlatform.system}.twg;

  programs.twg = {
    enable = true;
    package = dopplerLib.withSecrets {
      name = "twg";
      project = "tools";
      config = "atlassian";
      program = config.firstUse.commands.twg;
    };
    skillsDir = "${config.home.homeDirectory}/.agents/skills";
  };
}
