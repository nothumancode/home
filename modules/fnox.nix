{ pkgs, ... }:
let
  # Upstream's release binaries: newer than nixpkgs' fnox and only downloaded
  # and unpacked, never compiled. Linux uses the static musl builds, so no
  # patching is needed. To update, bump `version` and refresh every hash with:
  #   nix store prefetch-file https://github.com/jdx/fnox/releases/download/v<version>/fnox-<target>.tar.gz
  version = "1.52.0";
  targets = {
    x86_64-linux = {
      target = "x86_64-unknown-linux-musl";
      hash = "sha256-kRJSDKc/OhPtzf2C87E6S1s6en2uIwopOnKf4XZi2Rw=";
    };
    aarch64-linux = {
      target = "aarch64-unknown-linux-musl";
      hash = "sha256-xb2kcQkfVoFWSN/zLQ1wmoLifKXWyfXvoXQfych7ZDI=";
    };
    x86_64-darwin = {
      target = "x86_64-apple-darwin";
      hash = "sha256-N3DaAdwUVk+itG/ZiZWYczEqW9HxEw+HCKGJan5PKIg=";
    };
    aarch64-darwin = {
      target = "aarch64-apple-darwin";
      hash = "sha256-+Pus8qXpMsKETFYUTKIXSaFa3ZLURQXNG/U65uZ1hw8=";
    };
  };
  release =
    targets.${pkgs.stdenv.hostPlatform.system}
      or (throw "fnox: no release binary for ${pkgs.stdenv.hostPlatform.system}");

  fnox = pkgs.stdenvNoCC.mkDerivation {
    pname = "fnox";
    inherit version;
    src = pkgs.fetchurl {
      url = "https://github.com/jdx/fnox/releases/download/v${version}/fnox-${release.target}.tar.gz";
      inherit (release) hash;
    };
    sourceRoot = ".";
    dontConfigure = true;
    dontBuild = true;
    installPhase = ''
      install -Dm755 fnox $out/bin/fnox
    '';
    meta.mainProgram = "fnox";
  };
in
{
  # Home Manager's built-in module; the binary above replaces nixpkgs' build.
  # No global config: with `settings` empty the module writes no
  # ~/.config/fnox/config.toml, so projects bring their own fnox.toml.
  programs.fnox = {
    enable = true;
    package = fnox;
    enableBashIntegration = true;
    enableZshIntegration = true;
    settings = {
      default_provider = "doppler";
      providers.doppler = {
        type = "doppler";
        project = "vault";
        config = "prd";
      };
      mcp.tools = [
        "get_secret"
        "exec"
        "request_secret"
      ];

      profiles.twg.secrets = {
        TWG_USER = { value = "TWG_USER"; provider = "doppler"; };
        TWG_SITE = {
          value = "TWG_SITE";
          provider = "doppler";
        };
        TWG_TOKEN = {
          value = "TWG_TOKEN";
          provider = "doppler";
        };
      };

      profiles.atlassian.secrets = {
        ATLASSIAN_API_TOKEN = {
          value = "ATLASSIAN_API_TOKEN";
          provider = "doppler";
        };
        ATLASSIAN_API_USERNAME = {
          value = "ATLASSIAN_API_USERNAME";
          provider = "doppler";
        };
        ATLASSIAN_BASE_URL = {
          value = "ATLASSIAN_BASE_URL";
          provider = "doppler";
        };
      };

      profiles.ghe.secrets = {
        GITHUB_ENTERPRISE_TOKEN = {
          value = "GITHUB_ENTERPRISE_TOKEN";
          provider = "doppler";
        };
        GITHUB_ENTERPRISE_HOST = {
          value = "GITHUB_ENTERPRISE_HOST";
          provider = "doppler";
        };
        GHE_NPM_TOKEN = {
          value = "GHE_NPM_TOKEN";
          provider = "doppler";
        };
      };

      profiles.gh.secrets = {
        GITHUB_TOKEN = {
          value = "GITHUB_TOKEN";
          provider = "doppler";
        };
        GITHUB_HOST = {
          value = "GITHUB_HOST";
          provider = "doppler";
        };
      };

      profiles.pi.secrets = {
        RADIUS_API_KEY = {
          value = "RADIUS_API_KEY";
          provider = "doppler";
        };
        OPENROUTER_API_KEY = {
          value = "OPENROUTER_API_KEY";
          provider = "doppler";
        };
      };
      
      daemon.enabled = true;
      daemon.share_across_commands = true;
    };
  };
}
