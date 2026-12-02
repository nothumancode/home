pkgs:
let
  inherit (pkgs) lib;
  settings = import ./settings.nix {
    inherit lib;
    inherit (pkgs) difftastic;
  };
  gitconfig = pkgs.writeText "workstation-gitconfig" (lib.generators.toGitINI settings);
in
pkgs.writeShellApplication {
  name = "git";
  runtimeInputs = [ pkgs.git-lfs ];
  text = ''exec ${lib.getExe pkgs.git} -c include.path=${gitconfig} "$@"'';
}
