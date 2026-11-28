{
  config,
  inputs,
  pkgs,
  dopplerLib,
  ...
}:

{
  firstUse.packages.jiradiff = inputs.jiradiff.packages.${pkgs.stdenv.hostPlatform.system}.default;

  home.packages = [
    (dopplerLib.withSecrets {
      name = "jiradiff";
      program = config.firstUse.commands.jiradiff;
      project = "vault";
      config = "prd";
      secrets = [
        "ATLASSIAN_BASE_URL"
        "ATLASSIAN_API_USERNAME"
        "ATLASSIAN_API_TOKEN"
      ];
    })
  ];
}
