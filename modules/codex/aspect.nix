{ self, ... }:
{
  flake.modules.homeManager.codex = { lib, pkgs, ... }: {
    imports = [ ./codex.nix ];
    programs.codex.package = lib.mkDefault self.packages.${pkgs.stdenv.hostPlatform.system}.codex;
  };
  perSystem =
    {
      config,
      inputs',
      pkgs,
      ...
    }:
    {
      packages.codex = inputs'.llm-agents.packages.codex;
      checks.codex-standalone = pkgs.runCommand "test-codex-standalone" { } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        ${pkgs.lib.getExe config.packages.codex} --version | grep -F -- ${pkgs.lib.escapeShellArg config.packages.codex.version}
        touch "$out"
      '';
    };
}
