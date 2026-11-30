# Shell, prompt, terminal multiplexer and the interactive CLI tools configured through programs.*.
{
  config,
  lib,
  pkgs,
  ...
}:

{
  # WSL appends the Windows PATH (dozens of /mnt/<drive> directories): every command lookup
  # and Tab completion scans them (370 ms instead of 7 ms), and their programs answer for
  # missing Linux tools. Windows programs still run by full path.
  home.sessionVariablesExtra = ''
    if [ -n "''${WSL_DISTRO_NAME:-}" ]; then
      PATH=$(printf '%s' "$PATH" | tr ':' '\n' | grep -v '^/mnt/[a-z]/' | paste -sd ':')
      export PATH
    fi
  '';

  programs = {
    bash = {
      enable = true;
      enableCompletion = true;

      historySize = 50000;
      historyFileSize = 200000;
      historyControl = [
        "ignoreboth"
        "erasedups"
      ];
      historyIgnore = [
        "ls"
        "ll"
        "la"
        "lt"
        "lla"
        "cd"
        "pwd"
        "exit"
        "clear"
        "fg"
        "bg"
      ];

      shellOptions = [
        "histappend"
        "checkwinsize"
        "extglob"
        "globstar"
        "checkjobs"
        "cdspell"
        "dirspell"
      ];

      shellAliases = {
        gs = "git status -sb";
        gc = "git commit -m";
        gp = "git push";
        gd = "git diff";
        gds = "git diff --staged";
        gl = "git log --oneline --graph --decorate -20";
      };

      # Load ble.sh after prompt hooks (direnv, zoxide) so it wraps them cleanly,
      # and skip it in non-TTY, dumb, CI, or AI-agent shells.
      initExtra = lib.mkOrder 2500 ''
        if [[ -t 0 && -t 1 && ''${TERM:-dumb} != dumb && -z ''${BLE_DISABLE:-} && -z ''${CI:-} && -z ''${PI_CODING_AGENT:-}''${CODEX_SANDBOX:-}''${CLAUDECODE:-} ]]; then
          PS1='\[\e[1m\]▲\[\e[0m\] \[\e[94m\]\w\[\e[0m\]\n\[\e[35m\]❯\[\e[0m\] '

          if [[ -v BLE_VERSION ]] || source "${pkgs.blesh}/share/blesh/ble.sh" --attach=prompt; then
            ${lib.optionalString config.programs.fzf.enable ''
              _ble_contrib_fzf_base="${config.programs.fzf.package}/share/fzf"
              ble-import -d integration/fzf-completion
              ble-import -d integration/fzf-key-bindings
            ''}
            ${lib.optionalString config.programs.zoxide.enable ''
              ble-import -d integration/zoxide
            ''}
            ble-bind -f up   'history-search-backward immediate-accept:point=end:hide-status'
            ble-bind -f down 'history-search-forward immediate-accept:point=end:hide-status'
          fi
        fi
      '';
    };

    direnv = {
      enable = true;
      enableGitIntegration = true;
      nix-direnv.enable = true;
      config.global = {
        hide_env_diff = true;
        warn_timeout = "30s";
      };
    };

    # Use direnv + nix-direnv for in-place shell activation rather than
    # devenv prompt hook, which spawns nested subshells on cd.
    devenv = {
      enable = true;
      enableBashIntegration = false;
      enableZshIntegration = false;
    };

    tmux = {
      enable = true;
      baseIndex = 1;
      clock24 = true;
      customPaneNavigationAndResize = true;
      escapeTime = 0;
      focusEvents = true;
      historyLimit = 100000;
      keyMode = "vi";
      mouse = true;
      terminal = "tmux-256color";

      extraConfig = ''
        # Truecolor and OSC 52 clipboard passthrough across SSH, WSL2, and cns sessions.
        set -as terminal-features ",*:RGB"
        set -s set-clipboard on

        # Forward modified Enter/Ctrl shortcuts (CSI-u) for Pi, Claude Code, and Codex.
        set -g extended-keys on
        set -g extended-keys-format csi-u

        set -g renumber-windows on
        set -g status-position bottom
        set -g status-style "bg=#171717,fg=#EDEDED"
        set -g status-left "#[fg=#52A8FF,bold] #S #[default] "
        set -g status-right "#[fg=#888888]%Y-%m-%d %H:%M "
        setw -g window-status-current-format "#[fg=#FFFFFF,bg=#333333,bold] #I:#W "
        setw -g window-status-format "#[fg=#888888] #I:#W "

        # Open splits and windows in the active pane working directory.
        bind | split-window -h -c "#{pane_current_path}"
        bind - split-window -v -c "#{pane_current_path}"
        bind c new-window -c "#{pane_current_path}"
      '';
    };

    bat = {
      enable = true;
      config = {
        style = "numbers,changes,header";
      };
    };

    eza = {
      enable = true;
      git = true;
      icons = "never";
      extraOptions = [ "--group-directories-first" ];
    };

    fd.enable = true;

    fzf = {
      enable = true;
      defaultCommand = "fd --type f --hidden --follow --exclude .git";
      defaultOptions = [
        "--height=40%"
        "--layout=reverse"
        "--border=rounded"
        "--info=inline-right"
      ];
      fileWidget = {
        command = "fd --type f --hidden --follow --exclude .git";
        options = [
          "--preview 'bat --color=always --style=numbers --line-range=:200 {} 2>/dev/null'"
        ];
      };
      changeDirWidget = {
        command = "fd --type d --hidden --follow --exclude .git";
        options = [
          "--preview 'eza --tree --level=2 --color=always --icons=never {} 2>/dev/null'"
        ];
      };
    };

    jq.enable = true;
    ripgrep.enable = true;

    uv = {
      enable = true;
    };

    zoxide.enable = true;
  };
}
