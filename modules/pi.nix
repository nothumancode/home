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
        "npm:@sanity-labs/pi-mcp-events"
      ];
    };
  };
}
