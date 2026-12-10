{ inputs, pkgs, ... }:
let
  inherit (pkgs) lib;

  claude-code = inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code;

  modelSettings = {
    model = "claude-opus-5-5";
    attribution = {
      commit = "";
      pr = "";
      sessionUrl = false;
    };
    modelSettings = {
      "claude-opus-5-5" = {
        effortLevel = "xhigh";
      };
      "claude-fable-5-2" = {
        effortLevel = "high";
      };
    };
    switchModelsOnFlag = false;
    effortLevel = "xhigh";
    advisorModel = "fable";
    alwaysThinkingEnabled = true;
    outputStyle = "Default";
    showThinkingSummaries = true;
    teammateDefaultModel = "claude-opus-5-5";
  };

  harnessSettings = {
    channelsEnabled = true;
    claudeInChromeDefaultEnabled = false;
    dialogExpiry = "60s";
    enableArtifact = true;
    enableWorkflows = true;
    feedbackDrafts = "off";
    feedbackSurveyRate = 0;
    inputNeededNotifEnabled = false;
    respectGitignore = true;
    respondToBashCommands = false;
    skipAutoPermissionPrompt = true;
    skipDangerousModePermissionPrompt = true;
    syncClaudeAiPlugins = true;
    syncClaudeAiSkills = true;
  };

  cacheSettings = {
    promptCacheTtl = "1h";
    subagentPromptcacheTtl = "1h";
  };

  contextManagementSettings = {
    autoCompactEnabled = true;
    autoCompactWindow = 400000;
    autoMemoryEnabled = true;
    idleCompaction = true;
  };

  tuiSettings = {
    autoScrollEnabled = true;
    bashEditDiffEnabled = true;
    copyFullResponse = true;
    editorMode = "vim";
    spellcheck = true;
    spinnerTipsEnabled = false;
    terminalProgressBarEnabled = true;
    theme = "auto";
    tui = "fullscreen";
  };
in
{
  programs.claude-code = {
    enable = true;
    package = claude-code;
    enableMcpIntegration = true;
    mutableSettings = false;
    settings = lib.mkMerge [
      modelSettings
      harnessSettings
      cacheSettings
      contextManagementSettings
      tuiSettings
    ];
  };
}
