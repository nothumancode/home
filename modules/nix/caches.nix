# Binary caches trusted by the Nix daemon (via `trust-caches`) and queried by Nix
# (~/.config/nix/nix.conf). Entries with `default = true` are queried for every command;
# entries with `default = false` are only trusted by the daemon so project flakes (e.g.
# devenv) can request them without warnings.
let
  caches = [
    {
      url = "https://thehuman.cachix.org";
      key = "thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w=";
      default = true;
    }
    {
      url = "https://nixpkgs-python.cachix.org";
      key = "nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU=";
      default = true;
    }
    {
      url = "https://devenv.cachix.org";
      key = "devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw=";
      default = false;
    }
    {
      url = "https://cache.numtide.com";
      key = "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=";
      default = true;
    }
  ];

  defaultUrls = map (c: c.url) (builtins.filter (c: c.default) caches);
  trustedUrls = map (c: c.url) caches;
  publicKeys = map (c: c.key) caches;

  mkTrustCaches =
    pkgs:
    let
      inherit (pkgs) lib;
      defaultSubstitutersLine = lib.concatStringsSep " " defaultUrls;
      trustedSubstitutersLine = lib.concatStringsSep " " trustedUrls;
      trustedPublicKeysLine = lib.concatStringsSep " " publicKeys;
      urlArray = lib.concatMapStringsSep " " lib.escapeShellArg trustedUrls;
      keyArray = lib.concatMapStringsSep " " lib.escapeShellArg publicKeys;
    in
    pkgs.writeShellApplication {
      name = "trust-caches";
      runtimeInputs = with pkgs; [
        coreutils
        diffutils
        gawk
        gnugrep
      ];
      text = ''
        usage() {
          cat <<'EOF'
        Usage: trust-caches [--check [--quiet]] [--dry-run] [--file PATH]

        Configure the Nix daemon to trust this profile's binary caches and signing keys.
        Targets /etc/nix/nix.custom.conf on Determinate Nix, otherwise /etc/nix/nix.conf.
        EOF
        }

        mode="apply"
        quiet=0
        target=""

        while [ "$#" -gt 0 ]; do
          case "$1" in
            --check)
              mode="check"
              ;;
            --dry-run)
              mode="dry-run"
              ;;
            --quiet|-q)
              quiet=1
              ;;
            --file)
              shift
              if [ "$#" -eq 0 ]; then
                echo "trust-caches: --file requires a path" >&2
                exit 2
              fi
              target="$1"
              ;;
            -h|--help)
              usage
              exit 0
              ;;
            *)
              echo "trust-caches: unknown argument: $1" >&2
              usage >&2
              exit 2
              ;;
          esac
          shift
        done

        expected_urls=(${urlArray})
        expected_keys=(${keyArray})

        check_daemon_trust() {
          local nix_bin
          nix_bin="$(command -v nix || echo /nix/var/nix/profiles/default/bin/nix)"
          if [ ! -x "$nix_bin" ]; then
            [ "$quiet" -eq 0 ] && echo "trust-caches: nix binary not found; skipping check" >&2
            return 0
          fi

          local config
          config="$(env -u NIX_CONFIG XDG_CONFIG_HOME=/nonexistent NIX_USER_CONF_FILES="" "$nix_bin" config show 2>/dev/null || true)"
          if [ -z "$config" ]; then
            [ "$quiet" -eq 0 ] && echo "trust-caches: failed to read Nix daemon config" >&2
            return 1
          fi

          local sys_substituters sys_trusted_substituters sys_keys
          sys_substituters="$(printf '%s\n' "$config" | awk -F' = ' '$1 == "substituters" { print $2 }')"
          sys_trusted_substituters="$(printf '%s\n' "$config" | awk -F' = ' '$1 == "trusted-substituters" { print $2 }')"
          sys_keys="$(printf '%s\n' "$config" | awk -F' = ' '$1 == "trusted-public-keys" { print $2 }')"

          local -a allowed_arr=() keys_arr=()
          read -r -a allowed_arr <<< "$sys_substituters $sys_trusted_substituters" || true
          read -r -a keys_arr <<< "$sys_keys" || true

          local missing=0 url key candidate found
          for url in "''${expected_urls[@]}"; do
            found=0
            for candidate in "''${allowed_arr[@]}"; do
              if [ "''${candidate%/}" = "''${url%/}" ]; then
                found=1
                break
              fi
            done
            if [ "$found" -eq 0 ]; then
              [ "$quiet" -eq 0 ] && echo "missing trusted substituter: $url" >&2
              missing=1
            fi
          done

          for key in "''${expected_keys[@]}"; do
            found=0
            for candidate in "''${keys_arr[@]}"; do
              if [ "$candidate" = "$key" ]; then
                found=1
                break
              fi
            done
            if [ "$found" -eq 0 ]; then
              [ "$quiet" -eq 0 ] && echo "missing trusted public key: $key" >&2
              missing=1
            fi
          done

          if [ "$missing" -eq 0 ]; then
            [ "$quiet" -eq 0 ] && echo "Nix daemon trusts all configured caches."
            return 0
          fi
          return 1
        }

        if [ "$mode" = "check" ]; then
          check_daemon_trust
          exit $?
        fi

        if [ -z "$target" ]; then
          target="/etc/nix/nix.conf"
          if [ -f /etc/nix/nix.conf ] && grep -Eq '^[[:space:]]*!?include[[:space:]]+.*nix\.custom\.conf' /etc/nix/nix.conf; then
            target="/etc/nix/nix.custom.conf"
          fi
        fi

        begin_marker="# BEGIN home-manager caches"
        end_marker="# END home-manager caches"
        managed_block="$(cat <<'EOF'
        # BEGIN home-manager caches
        extra-substituters = ${defaultSubstitutersLine}
        extra-trusted-substituters = ${trustedSubstitutersLine}
        extra-trusted-public-keys = ${trustedPublicKeysLine}
        # END home-manager caches
        EOF
        )"

        tmp="$(mktemp)"
        trap 'rm -f "$tmp"' EXIT

        if [ -f "$target" ]; then
          if grep -Fxq "$begin_marker" "$target" && grep -Fxq "$end_marker" "$target"; then
            MANAGED_BLOCK="$managed_block" awk -v begin="$begin_marker" -v end="$end_marker" '
              $0 == begin {
                print ENVIRON["MANAGED_BLOCK"]
                skip = 1
                next
              }
              skip && $0 == end {
                skip = 0
                next
              }
              !skip { print }
            ' "$target" > "$tmp"
          else
            cat "$target" > "$tmp"
            if [ -s "$tmp" ] && [ -n "$(tail -c 1 "$tmp")" ]; then
              printf '\n' >> "$tmp"
            fi
            if [ -s "$tmp" ]; then
              printf '\n' >> "$tmp"
            fi
            printf '%s\n' "$managed_block" >> "$tmp"
          fi
        else
          printf '%s\n' "$managed_block" > "$tmp"
        fi

        if [ -f "$target" ] && cmp -s "$target" "$tmp"; then
          echo "$target is already up to date."
          exit 0
        fi

        if [ -f "$target" ]; then
          diff -u "$target" "$tmp" || true
        else
          echo "Creating $target:"
          cat "$tmp"
        fi

        if [ "$mode" = "dry-run" ]; then
          exit 0
        fi

        run_as_root=()
        if [ "$(id -u)" -ne 0 ]; then
          run_as_root=(sudo)
        fi

        "''${run_as_root[@]}" install -D -m 0644 "$tmp" "$target"
        echo "Updated $target."

        if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
          "''${run_as_root[@]}" systemctl restart nix-daemon.service
          echo "Restarted nix-daemon.service."
        else
          echo "Restart nix-daemon for changes to take effect."
        fi
      '';
    };
in
{
  inherit
    caches
    defaultUrls
    trustedUrls
    publicKeys
    mkTrustCaches
    ;
}
