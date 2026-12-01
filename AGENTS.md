# Home Manager Configuration (`nothumancode/home`)

Personal Nix flake managing one Home Manager configuration for three accounts (`rodat`, `cua`, `root`) on x86_64-linux and aarch64-linux workstations, servers, VMs and containers (WSL, native Linux).

## Layout

- `flake.nix` — Flake inputs (all following the root `nixpkgs`), `accounts` (each account's name and home), `unfreePackages` (plain data), and for x86_64-linux and aarch64-linux one `pkgs` and the outputs `formatter` (the repo's `treefmt`), `packages.<account>` (the activation packages), `legacyPackages.homeConfigurations.<account>` and `checks` (the packages, and `style`).
- `bootstrap.sh` — One command from a bare host to an activated generation: installs Nix if missing, trusts the caches, downloads the generation CI built (no evaluation on the host), activates it, clones the repository and runs `logins`. See [A machine](README.md#a-machine). `tests/bootstrap.sh` runs it on fresh hosts in Docker.
- `home.nix` — Core Home Manager configuration: session variables, `targets.genericLinux`, the trimmed glibc locales, the unfree allowlist in `~/.config/nixpkgs/config.nix`, the nixpkgs registry pin, the cns service, the daily `nh clean` and nix-index with comma; imports every module.
- `modules/` — one file per area:
  - `packages.nix` — every plain `home.packages` entry (CLI tools, formatters and linters, tools from flake inputs). Add a package here unless it has settings: then enable it through `programs.*` in its area's module.
  - `shell.nix` — bash (with ble.sh; drops the Windows PATH on WSL), direnv/devenv, tmux, and the CLI tools configured through `programs.*` (bat, eza, fd, fzf, jq, ripgrep, uv, zoxide).
  - `git.nix` — git, delta, difftastic, lazygit and `gh`.
  - `nix.nix` (+ `nix/caches.nix`) — binary cache definitions, `~/.config/nix/nix.conf`, the `trust-caches` helper package (also exposed as `.#trust-caches`), and a read-only activation check.
  - `neovim.nix` — Neovim's plugins and language servers from nixpkgs, `~/.editorconfig`, and the links to `neovim/` (`init.lua`, `lua/home/*.lua` including the filetype→formatter/linter map `dev_tools.lua`, `colors/vercel.lua`).
  - `agents.nix` (+ `agents/logins.sh`) — Claude Code, Codex, Pi (settings, models, MCP servers, `open-tui.json` defaults), the `doppler run` wrappers of `pi` and `codex`, the `logins` command and brain's session hooks.
- `.github/workflows/ci.yml` — `build`: on an x86_64-linux and an aarch64-linux runner, `nix flake check` (builds the three generations, formatting and lints) and pushes to `thehuman`. `publish`: writes the generations' store paths to the `generations` branch. `bootstrap`: `tests/bootstrap.sh` on both runners. Pull requests from forks build only. `update-flake-lock.yml` opens a weekly lock-update PR and dispatches CI on its branch. See [Updates and the cache](README.md#updates-and-the-cache).

## Commands

| Command | What it does |
| --- | --- |
| `home-manager switch -b backup` | Switches to the working tree of `~/.config/home-manager` (it finds `flake.nix` there, then `legacyPackages.<system>.homeConfigurations.<account>` for the account that runs it; no `--impure`). `HOME_MANAGER_BACKUP_OVERWRITE=1` (a session variable) lets a `*.backup` left by an earlier switch be replaced instead of failing the switch. |
| `nix build .#rodat` | Builds an account's activation package (`.#cua`, `.#root`). |
| `logins` | Lists the per-machine logins, whether each is done and the command for each missing one; `logins --setup` offers to run them. Exit status 1 while one is missing. |
| `tests/bootstrap.sh --ref <branch or commit>` | Sets up three fresh hosts in Docker with `bootstrap.sh`, one per account, from the generations CI published for that commit; fails when a host builds anything. Needs Docker, and CI to have built the commit. |
| `nix fmt` | The repo formatter (`nixfmt-tree` extended with `deadnix` and `stylua`); `nix fmt -- --ci` fails on unformatted files. |
| `nix flake check -L` | Builds the generations and the style check (formatting, `statix`, `actionlint`, `shellcheck`, and that `bootstrap.sh` lists the caches of `modules/nix/caches.nix`). |

## Verification Workflow

1. After edits, run `nix fmt`.
2. Run `nix flake check -L`.
3. After a change to `bootstrap.sh`, `modules/agents/logins.sh` or the workflow, push the branch and let CI's `bootstrap` job run `tests/bootstrap.sh` on both systems; locally it needs Docker and a commit CI has built (`tests/bootstrap.sh --ref <branch>`).
4. Remember: Nix flakes only see **git-tracked** files inside a git repo. Newly created files (e.g. under `.github/` or `modules/`) must be `git add`ed (`git add -N` is enough) before `nix flake check` or `home-manager switch` will include them. `nix fmt` also skips git-ignored paths (`.agents/`, `.claude/`).

## Conventions & Gotchas

- **Do not shadow `pkgs.*` in `extraSpecialArgs`:** modules use `with pkgs; [ ... ]`, so a special argument named like a package (e.g. `cachix`) would replace it there.
- **Three accounts, two systems, never read from the environment:** a generation embeds its user name and home, so `accounts` in `flake.nix` fixes them (`rodat` in `/home/rodat`, `cua` in `/home/cua`, `root` in `/root`) and CI builds and pushes each for x86_64-linux and aarch64-linux. Do not use `builtins.getEnv`/`--impure`. Nix is not used on macOS; do not add Darwin gating. Keep sporadic and project-specific tools (like `twg` or `jiradiff`) in project flakes rather than this profile.
- **Binary caches need the daemon's trust, once per machine and never via `trusted-users`:** `modules/nix/caches.nix` is the list of binary caches and keys; `modules/nix.nix` writes the defaults to `~/.config/nix/nix.conf` and provides `trust-caches` (also runnable ad-hoc via `nix run .#trust-caches`) to update `/etc/nix/nix.custom.conf` (`/etc/nix/nix.conf` without Determinate) and restart `nix-daemon`. `bootstrap.sh` does the same before it fetches anything, from its own copy of the list, because it runs before Nix can evaluate the flake; the `style` check fails when the copy differs, so change both. Until the daemon trusts them, Nix warns `ignoring untrusted substituter` and builds those locally. `trusted-users` would let every process of the user, coding agents included, reconfigure the daemon. The lines for a base image's `/etc/nix/nix.custom.conf`, or the Determinate installer's `--extra-conf`. Keep `extra-substituters`: without it nothing asks for the caches before the first activation has written `~/.config/nix/nix.conf`, and a first switch builds everything:

  ```
  extra-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://cache.numtide.com
  extra-trusted-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://devenv.cachix.org https://cache.numtide.com
  extra-trusted-public-keys = thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w= nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
  ```
- **Agent hooks are not declared in Nix:** a list declared in `programs.claude-code.settings` (or `programs.codex.hooks`) replaces the one in the agent's mutable settings file on every switch, wiping hooks other tools added. So `modules/agents.nix` leaves `programs.brain.enable*Integration` off and sets `installHooks`, which runs `brain install` at every switch instead; it only touches brain's own entries and writes nothing when they are current. Do not add `--service` (the watcher is the module's systemd unit; a second, hand-installed unit makes activation fail).
- **Logins are per machine and by hand; activation is offline:** activation makes no network calls and logs nothing in. `logins` (`modules/agents/logins.sh`) is the list of what a machine logs in to, and `bootstrap.sh` ends with it (see [Logins](README.md#logins)): `doppler login`, `claude auth login`, `gh auth login` for github.com (its git credential helper is declared in `git.nix`), `pi auth login radius`, `cns pair`, and optionally `codex login`; for GitHub Enterprise `gh auth login` + `gh auth setup-git --hostname <host>` (the work identity is an `includeIf` in the unmanaged `~/.gitconfig`). A tool that gains or loses a login changes `logins.sh` and that table. Do not add activation steps that log in or fetch secrets.
- **`pi` and `codex` need Doppler:** both are wrappers in `modules/agents.nix` that start the agent through `doppler run` (project `default`, configs `dev_pi` and `dev_codex`) for their gateway keys, so neither starts before `doppler login`; the wrapper then says so. Nothing else reads Doppler, and the configuration itself holds no secret.
- **The `generations` branch belongs to CI:** `publish` writes there the store path of every account's generation, per commit (`revs/COMMIT/SYSTEM`) and per branch head (`refs/BRANCH/SYSTEM`), one `ACCOUNT HOME STORE-PATH` line each, after checking the cache has them. `bootstrap.sh` reads only that, which is why a new host evaluates nothing. Do not edit or delete the branch by hand; a commit CI has not built falls back to evaluating on the host, after saying so.
- **Project toolchains are not global:** compilers and package managers (Go, gcc/make/pkg-config, pnpm, bun, TypeScript, pinned Pythons) come from each project's own environment (`devenv.nix` or the project flake). Run one-off tools with `, <command>` (comma) or `nix run nixpkgs#<package>`. Only `nodejs_24` and `python3` stay global, for agents and scripts.
