{
  lib,
  inputs,
  pkgs,
  ...
}:

let
  llmAgents = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi;
  claudeCode = pkgs.writeShellApplication {
    name = "claude";
    passthru = { inherit (llmAgents.claude-code) version; };
    runtimeInputs = [
      pkgs.doppler
    ];
    text = ''
      ${lib.getExe pkgs.doppler} run \
        --project default \
        --config dev_claude \
        -- \
        ${lib.getExe llmAgents.claude-code} "$@"
    '';
  };
in
{
  programs = {
    claude-code = {
      enable = true;
      package = claudeCode;
      enableMcpIntegration = true;
      mutableSettings = true;
      settings = {
        env = {
          CLAUDE_CODE_IDLE_COMPACT_MIN_TOKENS = "100000";
        };
        permissions = {
          defaultMode = "auto";
        };
        defaultModel = "claude-opus-5-5";
        modelSettings = {
          "claude-fable-5-2" = {
            effortLevel = "high";
          };
          "claude-opus-5-5" = {
            effortLevel = "xhigh";
          };
        };
        promptCacheTtl = "1h";
        subagentPromptCacheTtl = "1h";
        enableWorkflows = true;
        advisor = "fable";
        autoCompactEnabled = true;
        autoCompactWindow = 400000;
        idleCompaction = true;
        awaySummaryEnabled = true;
        autoMemoryEnabled = true;
        theme = "dark";
        tui = "fullscreen";
        outputStyle = "Concise";
        effortLevel = "high";
        spinnerTipsEnabled = false;
        showThinkingSummaries = true;
        showTurnDuration = true;
        terminalProgressBarEnabled = true;
        copyOnSelect = true;
        autoScrollEnabled = true;
        bashEditDiffEnabled = true;
        skipDangerousModePermissionPrompt = true;
        attribution = {
          commit = "";
          pr = "";
          sessionUrl = false;
        };
        channelsEnabled = true;
        extraKnownMarketplaces = {
          "claude-mods" = {
            source = {
              source = "git";
              url = "https://github.com/thehumanworks/claude-mods.git";
            };
          };
        };
        enabledPlugins = {
          "async-compaction@claude-mods" = true;
          "handoff@claude-mods" = true;
          "turn-stats@claude-mods" = true;
        };
      };
    };
  };
}
