# Home Manager Configuration (`nothumancode/home`)

Personal Nix flake managing one Home Manager configuration for one account (`rodat`) on x86_64-linux workstations, servers and VMs (WSL, native Linux).

## Layout

- `flake.nix` — Flake inputs (all following the root `nixpkgs`), `unfreePackages` (plain data), one `pkgs` and the configuration for x86_64-linux, and the outputs `formatter` (the repo's `treefmt`), `packages.rodat` (the activation package), `legacyPackages.homeConfigurations.rodat` and `checks`.
- `home.nix` — Core Home Manager configuration: the account (`rodat`, `/home/rodat`), session variables, `targets.genericLinux`, the trimmed glibc locales, the unfree allowlist in `~/.config/nixpkgs/config.nix`, the nixpkgs registry pin, the cns service, the daily `nh clean` and nix-index with comma; imports every module.
- `modules/` — one file per area:
  - `packages.nix` — every plain `home.packages` entry (CLI tools, formatters and linters, tools from flake inputs). Add a package here unless it has settings: then enable it through `programs.*` in its area's module.
  - `bash/` — independent flake for configured Bash, with shared preferences/ble.sh setup and the `bash.nix` Home Manager adapter. `cli.nix` owns direnv/devenv, tmux and shell-independent CLI tools.
  - `git.nix` — git, delta, difftastic, lazygit and `gh`.
  - `nix/` (standalone flake, `nix.nix` adapter and `caches.nix` policy) — binary cache definitions, `~/.config/nix/nix.conf`, the `trust-caches` helper package (also exposed as `.#trust-caches`), and a read-only activation check.
  - `neovim.nix` — Neovim's plugins and language servers from nixpkgs, `~/.editorconfig`, and the links to `neovim/` (`init.lua`, `lua/home/*.lua` including the filetype→formatter/linter map `dev_tools.lua`, `colors/vercel.lua`).
  - `agents.nix` — Claude Code, Codex, Pi (settings, models, MCP servers, `open-tui.json` defaults) and brain's session hooks.
- `.github/workflows/ci.yml` — On an x86_64-linux runner: `nix flake check` (builds the generation, formatting and lints) and pushes to `thehuman`. Pull requests from forks build only. `update-flake-lock.yml` opens a weekly lock-update PR and dispatches CI on its branch. See [Updates and the cache](README.md#updates-and-the-cache).

## Commands

| Command | What it does |
| --- | --- |
| `home-manager switch -b backup` | Switches to the working tree of `~/.config/home-manager` (it finds `flake.nix` there, then `legacyPackages.x86_64-linux.homeConfigurations.rodat`; no `--impure`). `HOME_MANAGER_BACKUP_OVERWRITE=1` (a session variable) lets a `*.backup` left by an earlier switch be replaced instead of failing the switch. |
| `nix build .#rodat` | Builds the activation package. |
| `nix fmt` | The repo formatter (`nixfmt-tree` extended with `deadnix` and `stylua`); `nix fmt -- --ci` fails on unformatted files. |
| `nix flake check -L` | Builds the generation and the style check (formatting, `statix`, `actionlint`). |

## Verification Workflow

1. After edits, run `nix fmt`.
2. Run `nix flake check -L`.
3. Remember: Nix flakes only see **git-tracked** files inside a git repo. Newly created files (e.g. under `.github/` or `modules/`) must be `git add`ed (`git add -N` is enough) before `nix flake check` or `home-manager switch` will include them. `nix fmt` also skips git-ignored paths (`.agents/`, `.claude/`).

## Conventions & Gotchas

- **Do not shadow `pkgs.*` in `extraSpecialArgs`:** modules use `with pkgs; [ ... ]`, so a special argument named like a package (e.g. `cachix`) would replace it there.
- **One account, x86_64-linux only, never read from the environment:** a generation embeds its user name and home, so both are fixed in `home.nix` (`rodat`, `/home/rodat`) and built and pushed by CI. Do not use `builtins.getEnv`/`--impure`. Nix is not used on macOS; do not add Darwin gating. Keep sporadic and project-specific tools (like `twg` or `jiradiff`) in project flakes rather than this profile.
- **Binary caches need the daemon's trust, once per machine and never via `trusted-users`:** `modules/nix/caches.nix` is the single list of binary caches and keys; `modules/nix/nix.nix` writes the defaults to `~/.config/nix/nix.conf` and provides `trust-caches` (also runnable ad-hoc via `nix run .#trust-caches`) to update `/etc/nix/nix.custom.conf` (`/etc/nix/nix.conf` without Determinate) and restart `nix-daemon`. Until the daemon trusts them, Nix warns `ignoring untrusted substituter` and builds those locally. `trusted-users` would let every process of the user, coding agents included, reconfigure the daemon. Equivalent lines for the Determinate installer's `--extra-conf`:

  ```
  extra-trusted-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://devenv.cachix.org https://cache.numtide.com
  extra-trusted-public-keys = thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w= nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
  ```
- **Agent hooks are not declared in Nix:** a list declared in `programs.claude-code.settings` (or `programs.codex.hooks`) replaces the one in the agent's mutable settings file on every switch, wiping hooks other tools added. So `modules/agents.nix` leaves `programs.brain.enable*Integration` off and sets `installHooks`, which runs `brain install` at every switch instead; it only touches brain's own entries and writes nothing when they are current. Do not add `--service` (the watcher is the module's systemd unit; a second, hand-installed unit makes activation fail).
- **Logins are per machine and by hand; activation is offline:** activation makes no network calls and logs nothing in. A new machine logs in once (see [A machine](README.md#a-machine)): `/login` in Claude Code, `gh auth login` for github.com (its git credential helper is declared in `git.nix`), `gh auth login` + `gh auth setup-git --hostname <host>` for GitHub Enterprise (the work identity is an `includeIf` in the unmanaged `~/.gitconfig`), `codex login`, `/login` in Pi (OpenAI, and the Vercel AI Gateway API key), `pi mcp login exa`, and `doppler login` for injecting secrets by hand. Do not add activation steps that log in or fetch secrets.
- **Project toolchains are not global:** compilers and package managers (Go, gcc/make/pkg-config, pnpm, bun, TypeScript, pinned Pythons) come from each project's own environment (`devenv.nix` or the project flake). Run one-off tools with `, <command>` (comma) or `nix run nixpkgs#<package>`. Only `nodejs_24` and `python3` stay global, for agents and scripts.
