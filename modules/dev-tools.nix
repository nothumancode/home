# Formatters and linters on the shell's PATH: the same tools nvim runs
# (modules/nixvim.nix), for the command line, scripts and git hooks.
{ lib, pkgs, ... }:
let
  # `treefmt` formats every tracked file in the current git tree, like
  # nixfmt-tree does for Nix alone, with the formatters nvim uses on save.
  # A devshell's own treefmt comes first on PATH and keeps its project config.
  treefmt = pkgs.treefmt.withConfig {
    runtimeInputs = with pkgs; [
      mo
      nixfmt
      ruff
      prettier
      shfmt
      taplo
    ];
    # Outside a git repo treefmt would fall back to the config file's directory,
    # /nix/store, and walk all of it; fail instead.
    settings.tree-root-cmd = "git rev-parse --show-toplevel";
    settings.formatter = {
      nixfmt = {
        command = "nixfmt";
        includes = [ "*.nix" ];
      };
      # Sort imports, then format, as conform does on save.
      ruff-imports = {
        command = "ruff";
        options = [
          "check"
          "--select"
          "I"
          "--fix"
        ];
        includes = [
          "*.py"
          "*.pyi"
        ];
        priority = 1;
      };
      ruff-format = {
        command = "ruff";
        options = [ "format" ];
        includes = [
          "*.py"
          "*.pyi"
        ];
        priority = 2;
      };
      prettier = {
        command = "prettier";
        options = [ "--write" ];
        includes = [
          "*.js"
          "*.jsx"
          "*.mjs"
          "*.cjs"
          "*.ts"
          "*.tsx"
          "*.mts"
          "*.cts"
          "*.json"
          "*.jsonc"
          "*.yaml"
          "*.yml"
          "*.md"
          "*.css"
          "*.scss"
          "*.html"
        ];
      };
      # 2-space indent (Google shell style), as in nvim. Any -i flag makes
      # shfmt ignore .editorconfig, which conform's shfmt still honours.
      shfmt = {
        command = "shfmt";
        options = [
          "-w"
          "-i"
          "2"
        ];
        includes = [
          "*.sh"
          "*.bash"
        ];
      };
      taplo = {
        command = "taplo";
        options = [ "format" ];
        includes = [ "*.toml" ];
      };
    };
  };

  # nixpkgs' nixfmt-tree installs its command as `treefmt`; this is that
  # command under the name you'd type, run with only the nixfmt formatter.
  nixfmt-tree = pkgs.writeShellScriptBin "nixfmt-tree" ''
    exec ${lib.getExe treefmt} --formatters nixfmt "$@"
  '';
in
{
  home.packages = [
    treefmt
    nixfmt-tree
  ]
  ++ (with pkgs; [
    # Nix: format, lint (anti-patterns), dead code
    nixfmt
    statix
    deadnix
    # Python: format and lint (`ruff format`, `ruff check`), type check
    ruff
    basedpyright
    # JS/TS, JSON, YAML, Markdown, CSS, HTML: format. JS/TS: lint without
    # project config (a project's eslint runs from its node_modules).
    prettier
    oxlint
    # Shell
    shfmt
    shellcheck
    # TOML: `taplo format`, `taplo check`
    taplo
    # Markdown: `rumdl check`
    rumdl
    # JSON: query and validate
    jq
  ]);

  # Prettier leaves prose lines unwrapped, so rumdl's 80-column rule would flag
  # every paragraph. rumdl reads this only where a project has no rumdl or
  # markdownlint config of its own.
  xdg.configFile."rumdl/rumdl.toml".text = ''
    [global]
    disable = ["MD013"]
  '';
}
