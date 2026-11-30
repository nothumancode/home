# Every plain package in the profile. Tools with settings are enabled through programs.* in
# their own module (shell.nix, git.nix, neovim.nix, agents.nix) or in home.nix. Project toolchains (Go, gcc/make/pkg-config, pnpm, bun, TypeScript,
# pinned Pythons) come from each project's own environment; anything else runs once with
# `, <command>` (nix-index-database comma).
{ inputs, pkgs, ... }:

let
  inherit (pkgs.stdenv.hostPlatform) system;
in
{
  home.packages = with pkgs; [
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
    # GHC 9.10 provides the time and Cabal-syntax versions required by
    # hadolint's language-docker and spdx dependencies.
    (haskell.lib.compose.justStaticExecutables haskell.packages.ghc910.hadolint)

    # Git
    git-absorb

    # From this flake's inputs
    inputs.kbtd.packages.${system}.default # Kanban `todomd` CLI
    inputs.wit.packages.${system}.default
  ];
}
