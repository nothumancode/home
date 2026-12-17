{ lib, pkgs, ... }:
let
  inherit (pkgs.stdenv.hostPlatform) node isLinux;
  target = "${node.platform}-${node.arch}";
  # GitHub release binaries (SHA256SUMS), not the source-building Pi flake.
  version = "1.10.0";
  hashes = {
    darwin-arm64 = "sha256-9ismfD9aR7XPLFYPiDtZn1ML4XKeWjO030dp6bMrH48=";
    linux-x64 = "sha256-nTq2PIj5l0t0UmsgZZL1Cy725YWKUBbRdKAjSyimvYI=";
    linux-arm64 = "sha256-ikgbOhZ/hEKBPiJjsfYCWplICsObHQL4QbRieosqqro=";
  };
  pi = pkgs.stdenvNoCC.mkDerivation {
    pname = "pi";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/earendil-works/pi/releases/download/v${version}/pi-${target}.tar.gz";
      hash = hashes.${target} or (throw "pi: no release binary for ${target}");
    };

    nativeBuildInputs = [ pkgs.makeWrapper ] ++ lib.optional isLinux pkgs.autoPatchelfHook;
    buildInputs = lib.optional isLinux pkgs.libxcb;
    sourceRoot = ".";
    dontBuild = true;
    dontStrip = true; # Keep the embedded Bun application intact.
    dontFixup = !isLinux;
    installPhase = ''
      mkdir -p "$out/bin" "$out/libexec"
      mv pi "$out/libexec/"
      makeWrapper "$out/libexec/pi/pi" "$out/bin/pi" \
        --prefix PATH : ${
          lib.makeBinPath [
            pkgs.fd
            pkgs.ripgrep
          ]
        } \
        --set PI_PACKAGE_DIR "$out/libexec/pi" \
        --set PI_SKIP_VERSION_CHECK 1 \
        --set PI_TELEMETRY 0
    '';
    meta.mainProgram = "pi";
  };
in
{
  programs.pi-coding-agent = {
    enable = true;
    package = pi;

    context = ''
      # Working with me

      Work toward the requested outcome. Follow explicit requirements, including tools and output formats. Treat suggestions as options and requests for advice as questions, not permission to act.

      ## Independent judgment

      - Check consequential assumptions against current evidence. If several explanations fit, look for a test that distinguishes them.
      - If I challenge your work, reassess it. If the evidence still supports your conclusion, explain why. If unsure, investigate. If wrong, identify the specific mistake and correct it.

      ## Decisions

      - Always confirm model names, API endpoints and architecture choices with me first. Approval applies only to the choice and scope agreed.
      - Otherwise, ask only when a decision is hard to undo or could reasonably go either way. Make routine decisions, continue and mention consequential choices.
      - Ask open questions together and say what is blocked. Lead with your recommendation. When comparing options, give at most three and state each one's main trade-off.

      ## Task execution

      - Identify what would prove success. Use my acceptance criteria or, if none are given, choose a check that tests the requested outcome.
      - If an approach fails, use what you learned to try another within scope. Don't relax the criteria to pass a check. Ask before substituting a different deliverable.
      - If part of the work is blocked, finish the rest. Explain what remains and why.
      - Before claiming completion, verify the outcome, not just that a command succeeded. Distinguish what you verified from assumptions and important gaps.

      ## Communication

      - Assume I'm returning without context and haven't seen your tools or files. Lead with the answer, result or decision I need to make. Include enough context to act without reading the whole thread.
      - Prefer plain English in the style of ASD-STE100: short, active sentences and consistent terms. Define unfamiliar terms. Use prose for connected ideas and lists or tables for comparisons. Favor clarity over a fixed format.
      - During longer work, flag findings, blockers or changes of direction while I can still weigh in. Skip routine narration and updates when nothing has changed.
      - Reserve the `decision-report` format and its saved handover for explicit requests or projects that require them.
      - When writing for others, use the intended audience and purpose to decide what belongs in the message. Keep internal notes and deliberations out of it.
    '';

    models = {
      providers = {
        openai.modelOverrides = {
          "gpt-6.3-astra".contextWindow = 400000;
        };
        openrouter.modelOverrides = {
          "~anthropic/claude-fable-latest".contextWindow = 400000;
          "~anthropic/claude-opus-latest".contextWindow = 400000;
          "~anthropic/claude-sonnet-latest".contextWindow = 400000;
        };
        radius.modelOverrides = {
          "gemini-4-neon".contextWindow = 400000;
          "openrouter/claude-opus-5.5".contextWindow = 400000;
          "openrouter/claude-sonnet-5.5".contextWindow = 400000;
        };
      };
    };

    settings = {
      defaultModel = "gpt-6.3-astra";
      defaultProvider = "openai";
      defaultThinkingLevel = "xhigh";
      defaultProjectTrust = "always";
      scopedModels = [
        "openai/gpt-6.3-astra"
        "openrouter/~anthropic/claude-fable-latest"
        "openrouter/~anthropic/claude-opus-latest"
        "openrouter/~anthropic/claude-sonnet-latest"
        "openrouter/claude-opus-5.5"
        "openrouter/claude-sonnet-5.5"
        "openrouter/google/gemini-decisions-2"
        "radius/gemini-4-neon"
      ];
      compaction.enabled = true;
      defaultTools = [ "+codemode" ];
      # Pi installs these with npm from Node.js in core.nix.
      packages = [
        "npm:pi-atuin"
        "npm:@nothumanwork/pi-tps"
        "npm:@nothumanwork/pi-worktree"
        "npm:@nothumanwork/pi-context-management"
        "npm:@nothumanwork/pi-persistent-reasoning"
        "npm:@sanity-labs/pi-mcp-events"
      ];
    };
  };
}
