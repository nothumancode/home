# tmux, themed by catppuccin.tmux (catppuccin.autoEnable in shell.nix), prefix Ctrl-b.
{ ... }:
{
  programs.tmux = {
    enable = true;
    shortcut = "b"; # prefix stays Ctrl-b
    terminal = "tmux-256color";
    mouse = true;
    baseIndex = 1; # windows and panes count from 1, like the number row
    escapeTime = 0; # no pause after Esc in vim
    focusEvents = true; # lets vim notice files changed outside it
    historyLimit = 50000;

    # Runs after the catppuccin plugin, so its colours and modules exist here.
    extraConfig = ''
      # Windows Terminal (TERM=xterm-256color) does 24-bit colour.
      set -as terminal-features ",xterm-256color:RGB"
      set -g renumber-windows on

      # New windows and splits open in the current pane's directory.
      bind c new-window -c "#{pane_current_path}"
      bind '"' split-window -v -c "#{pane_current_path}"
      bind % split-window -h -c "#{pane_current_path}"

      # atuin's pty_proxy (atuin.nix) wraps every shell, so tmux sees `atuin` as each
      # pane's program: name windows after their directory instead.
      set -g automatic-rename-format "#{b:pane_current_path}"

      # Right: the session, which turns red while the prefix is held.
      set -g status-left ""
      set -g status-right-length 100
      set -g status-right "#{E:@catppuccin_status_session}"
    '';
  };

  # The Arch profiles in Windows Terminal use Hurmit Nerd Font, so the rounded glyphs render.
  catppuccin.tmux.extraConfig = ''
    set -g @catppuccin_window_status_style "rounded"
    set -g @catppuccin_window_text " #W"
    set -g @catppuccin_window_current_text " #W"
  '';
}
