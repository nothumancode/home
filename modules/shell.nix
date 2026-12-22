{
  config,
  lib,
  pkgs,
  ...
}:
let
  # Atuin handles Ctrl-R and Up; keep a native history file as a fallback.
  historySize = 100000;

  starshipFlavor = config.catppuccin.starship.flavor;
  starshipPalette =
    (lib.importTOML "${config.catppuccin.sources.starship}/${starshipFlavor}.toml")
    .palettes."catppuccin_${starshipFlavor}";
in
{
  # Theme both shells through Starship and vivid, and other supported programs.
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "mocha";
    accent = "mauve";
  };

  home.shellAliases = {
    gs = "git status";
    gd = "git diff";
    gc = "git commit -m";
    ga = "git add -A";
    gp = "git push";
    ls = "lsd";
  };

  programs.zsh = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    enableCompletion = true;
    defaultKeymap = "emacs"; # Don't let EDITOR=nvim switch Zsh to vi mode.

    # Non-interactive shells skip .zshrc, so give them mise shims instead.
    envExtra = ''
      if [[ ! -o interactive && -x ~/.local/bin/mise ]]; then
        eval "$(~/.local/bin/mise activate zsh --shims)"
      fi
    '';
    initContent = ''
      if [[ -x ~/.local/bin/mise ]]; then
        eval "$(~/.local/bin/mise activate zsh)"
      fi
    '';

    history = {
      size = historySize;
      save = historySize;
      ignoreAllDups = true;
    };
  };

  programs.bash = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    enable = true;
    enableCompletion = true;
    inherit historySize;
    historyFileSize = historySize;
    # bash-preexec (loaded for Atuin) strips `ignorespace`, so only dedupe here.
    historyControl = [
      "ignoredups"
      "erasedups"
    ];

    # This integration wraps PROMPT_COMMAND, so run it after Atuin, Starship
    # and autojump have installed their hooks.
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
      # Same roles as neovim: blue directories, mauve (the accent) for the branch.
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

  # Jump to frequently used directories with `j <dir>`.
  programs.autojump.enable = true;
}
