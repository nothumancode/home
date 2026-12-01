{ self, ... }:
{
  flake.modules.homeManager.claude = { lib, pkgs, ... }: {
    imports = [ ./claude.nix ];
    programs.claude-code.package =
      lib.mkDefault
        self.packages.${pkgs.stdenv.hostPlatform.system}.claude;
  };
  perSystem =
    {
      config,
      inputs',
      pkgs,
      ...
    }:
    {
      packages.claude = inputs'.llm-agents.packages.claude-code;
      checks.claude-standalone = pkgs.runCommand "test-claude-standalone" { } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        ${pkgs.lib.getExe config.packages.claude} --version | grep -F -- ${pkgs.lib.escapeShellArg config.packages.claude.version}
        touch "$out"
      '';
    };
}
