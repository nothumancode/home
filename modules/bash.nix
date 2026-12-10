{ config, lib, ... }:
let
  starshipFlavor = config.catppuccin.starship.flavor;
  starshipPalette =
    (lib.importTOML "${config.catppuccin.sources.starship}/${starshipFlavor}.toml")
    .palettes."catppuccin_${starshipFlavor}";
in
{
  # Theme every enabled program that has a catppuccin port (atuin, starship,
  # vivid, …). Bash has no port of its own: it is themed through its prompt
  # (starship) and LS_COLORS (vivid).
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "mocha";
    accent = "mauve";
  };

  programs.bash = {
    enable = true;
    enableCompletion = true;

    # atuin owns interactive history (Ctrl-R / Up) and skips space-prefixed
    # commands itself. This plain-text file is only a fallback. bash-preexec
    # (loaded for atuin) strips `ignorespace`, so only dedupe here.
    historyControl = [
      "ignoredups"
      "erasedups"
    ];
    historySize = 100000;
    historyFileSize = 100000;

    shellAliases = {
      gs = "git status";
      gd = "git diff";
      gc = "git commit -m";
      ga = "git add -A";
      gp = "git push";
      ls = "lsd";
    };

    # Home Manager now owns ~/.bashrc, so the terminal's shell integration that
    # used to live there moves here. It snapshots and wraps PROMPT_COMMAND, so
    # it must run after atuin, starship and autojump have installed their
    # hooks.
    initExtra = lib.mkOrder 2000 ''
      if [[ -f ~/.intelligent-terminal/shell-integration_v3.sh ]]; then
        . ~/.intelligent-terminal/shell-integration_v3.sh
      fi
    '';
  };

  # Prompt, themed by catppuccin.starship. That port only adds a palette, so a
  # default style keeps its terminal ANSI colour unless its name is in the
  # palette: directory (cyan) and git_branch (purple) came out off-theme.
  programs.starship = {
    enable = true;
    settings = {
      # Same roles as the old neovim theme: blue directories, mauve (the accent) for the branch.
      directory.style = "bold blue";
      git_branch.style = "bold mauve";
      package.style = "bold peach"; # default is 256-colour 208

      # Other modules that default to cyan or purple get the colours
      # catppuccin's own terminal themes use for those slots.
      palettes."catppuccin_${starshipFlavor}" = {
        cyan = starshipPalette.teal;
        purple = starshipPalette.pink;
      };
    };
  };

  # LS_COLORS for ls, lsd, fd, tree, …, themed by catppuccin.vivid.
  programs.vivid.enable = true;

  # `j <dir>` jumping (replaces the renamed programs.bash.enableAutojump).
  programs.autojump.enable = true;
}
