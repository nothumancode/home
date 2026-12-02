{ self, ... }:
{
  flake.modules.homeManager.pi = { lib, pkgs, ... }: {
    imports = [ ./pi.nix ];
    programs.pi-coding-agent.package =
      lib.mkDefault
        self.packages.${pkgs.stdenv.hostPlatform.system}.pi;
  };
  perSystem =
    {
      config,
      inputs',
      pkgs,
      ...
    }:
    {
      packages.pi = inputs'.llm-agents.packages.pi;
      checks.pi-standalone = pkgs.runCommand "test-pi-standalone" { } ''
        export HOME="$TMPDIR/home"
        mkdir -p "$HOME"
        ${pkgs.lib.getExe config.packages.pi} --version | grep -F -- ${pkgs.lib.escapeShellArg config.packages.pi.version}
        touch "$out"
      '';
    };
}
