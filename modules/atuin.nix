{ config, lib, ... }:
let
  cfg = config.programs.atuin;
  atuin = lib.getExe cfg.package;
in
{
  programs.atuin = {
    enable = true;
    # Home Manager generates init for the shell enabled in shell.nix.
    enableBashIntegration = true;
    enableZshIntegration = true;

    # Socket-activated systemd user service (sets daemon.enabled and
    # daemon.systemd_socket). Thread capture runs inside the daemon, so it
    # has to be up from login, not only after the first shell command.
    # Leave daemon.autostart unset: atuin rejects it with systemd_socket.
    daemon.enable = true;

    # Written to ~/.config/atuin/config.toml. Check keys against
    # `atuin default-config` for the pinned version: `atuin config get -r`
    # echoes back any key that is set, known or not.
    settings = {
      dialect = "uk";
      auto_sync = true;
      update_check = false;

      search_mode = "daemon-fuzzy";
      filter_mode = "global";
      enter_accept = true;
      command_chaining = true;
      keymap_mode = "emacs";

      # Up arrow walks this shell's history; Ctrl-R searches everything.
      filter_mode_shell_up_key_binding = "session";

      tmux = {
        enabled = true;
        width = "80%";
        height = "60%";
      };

      # `atuin history list` (and agents reading it) get the exit code,
      # directory and author (you, or the agent that ran it) on every line.
      history_format = "{time}\t{exit}\t{duration}\t{directory}\t{author}\t{command}";
      ui.columns = [
        "exit"
        "duration"
        "time"
        {
          type = "directory";
          width = 24;
        }
        "command"
      ];

      # Output capture: `atuin init` re-execs each interactive shell inside
      # `atuin pty-proxy`, which hands every command's terminal output to the
      # daemon (atuin_output / atuin_output_search over MCP). Experimental;
      # set pty_proxy.enabled = false to turn it off. Full-screen programs
      # (vim, less) and space-prefixed commands are not captured.
      pty_proxy.enabled = true;
      output = {
        enabled = true;
        # Per command; beyond this atuin keeps the start and the end. Big
        # enough for whole nix build logs.
        max_output_size = "8MB";
        max_disk_usage = "10%";
      };

      # Atuin AI: `?` on an empty prompt (or `atuin ai inline`) turns a request into a
      # command. Set here because its own "Enable" prompt can't write this read-only file.
      # It sends neither the directory nor the last command unless ai.opening.* says so.
      ai.enabled = true;

      # AI agent sessions (Claude Code, Codex, …): searchable with
      # `atuin threads search`, resumable with `atuin resume` (Ctrl-T),
      # and readable over MCP.
      threads = {
        capture = true;
        capture_tools = true;
        # Inside a git repo the resume picker opens on that repo's threads.
        filter_mode = "workspace";
      };
    };
  };

  # Restart the daemon on `home-manager switch` when its config changes.
  systemd.user.services.atuin-daemon.Unit.X-Restart-Triggers = lib.mkIf cfg.daemon.enable [
    "${config.xdg.configFile."atuin/config.toml".source}"
  ];

  # atuin reads ~/.atuin/config.toml in preference to ~/.config/atuin/config.toml
  # whenever it exists, which would silently override everything above.
  home.activation.atuinUnshadowConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    legacy=${lib.escapeShellArg "${config.home.homeDirectory}/.atuin/config.toml"}
    if [[ -f "$legacy" && ! -L "$legacy" ]]; then
      run mv $VERBOSE_ARG "$legacy" "$legacy.hm-backup"
    fi
  '';

  # Shared MCP server list (~/.config/mcp/mcp.json); Claude Code picks it up
  # through programs.claude-code.enableMcpIntegration.
  programs.mcp = {
    enable = true;
    servers.atuin = {
      command = atuin;
      args = [ "mcp" ];
    };
  };

  # Record the Bash commands Claude Code runs in atuin history, tagged with
  # the agent (what `atuin setup --agent-history` would write by hand).
  programs.claude-code.settings.hooks = lib.mkIf config.programs.claude-code.enable (
    lib.genAttrs [ "PreToolUse" "PostToolUse" "PostToolUseFailure" ] (_: [
      {
        matcher = "^Bash$";
        hooks = [
          {
            type = "command";
            command = "${atuin} hook claude-code";
          }
        ];
      }
    ])
  );
}
