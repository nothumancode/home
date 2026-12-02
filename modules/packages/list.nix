# Packages shared by the standalone tool bundle and Home Manager.
{ inputs, pkgs }:
let
  inherit (pkgs.stdenv.hostPlatform) system;
in
with pkgs;
[
  # Runtimes for scripts and agents (npx-launched MCP servers, ad-hoc Python)
  nodejs_24
  python3

  # Code intelligence, structured data, and task runners
  ast-grep
  hunk
  just
  lefthook
  sd
  sqlite
  watchexec
  yq-go

  # Secrets, security scanning, and Nix workflow tooling
  age
  cachix
  doppler
  gitleaks
  nix-output-monitor
  nix-tree
  nvd
  sops

  # Terminal, network, archive, and diagnostic utilities
  btop
  curl
  dnsutils
  file
  gnutar
  lsof
  openssh
  rsync
  tree
  unzip
  wget
  xz
  zip
  zstd

  # bubblewrap is the sandbox Claude Code and Codex run commands in.
  bubblewrap
  iproute2
  psmisc

  # Formatters and linters, for the shell, agents and Neovim (filetype mapping:
  # neovim/lua/home/dev_tools.lua).
  actionlint
  deadnix
  nixfmt
  nixfmt-tree # treefmt with nixfmt, for projects' own `nix fmt`
  prettier
  ruff # also Neovim's Python language server, with ty
  shellcheck
  shfmt
  statix
  stylua
  taplo
  ty
  yamllint

  # Git
  git-absorb

  # From this flake's inputs
  inputs.kbtd.packages.${system}.default # Kanban `todomd` CLI
  inputs.wit.packages.${system}.default
]
