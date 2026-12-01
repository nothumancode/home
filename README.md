# Home Manager

One configuration for workstations and servers: the coding agents with their
secrets, the development tools and the editor, the same everywhere. Day-to-day
commands are in [AGENTS.md](AGENTS.md).

## A machine

The workstation aspect builds profiles for `rodat`, `cua` and `root` on x86_64-linux and aarch64-linux. CI builds on x86_64-linux and pushes to the `thehuman` cache.

On a new machine:

1. Install Nix with a daemon:
   `curl -fsSL https://install.determinate.systems/nix | sh -s -- install`.
2. Optionally let the Nix daemon trust the binary caches so the first switch
   hits caches instead of building wit, capnshell and brain locally:

   ```sh
   nix run github:nothumancode/home#trust-caches
   ```
3. Clone this repository to `~/.config/home-manager` and activate it:

   ```sh
   nix run nixpkgs#home-manager -- switch -b backup --flake ~/.config/home-manager
   ```

4. Log in once; nothing logs in automatically:

   ```sh
   doppler login                         # full workstation agent launchers
   claude                                # /login
   gh auth login                         # github.com
   gh auth login --hostname <ghe-host>   # GitHub Enterprise, then:
   gh auth setup-git --hostname <ghe-host>
   codex login
   pi                                    # /login: OpenAI, and Vercel AI Gateway (API key)
   ```

   The work identity for enterprise repositories is an `includeIf` in your own
   `~/.gitconfig`; it is not part of this configuration.

Once activated, `home-manager switch -b backup` switches to the working tree.

## How the aspects fit together

The root uses [Dendritic Nix](https://dendrix.denful.dev/Dendritic.html). It discovers `modules/**/aspect.nix` with import-tree. Each feature contributes its Home Manager module at `modules.homeManager.<name>` and its packages, checks or development shells under the matching system. The standalone manifest in the same directory imports **the same aspect**. Other files there are private implementation or assets, not extra top-level modules. The workstation aspect selects features and owns account-specific settings; the quality aspect supplies the formatter and integration checks. No NixOS target or `extraSpecialArgs` is required.

## Use a feature without the full workstation

From this checkout, these commands use each feature’s own flake and lock file. None requires Home Manager:

```sh
nix run ./modules/bash                    # interactive; exit to return
nix run ./modules/nix -- --dry-run        # preview only
nix run ./modules/claude -- --version
nix run ./modules/pi -- --version
nix run ./modules/codex -- --version
```

The Bash launcher reads its packaged interactive rcfile instead of your `~/.bashrc`. It provides the same Bash history, aliases, shell options, completion, WSL PATH filter and ble.sh setup as the workstation. It does not install dotfiles or change your login shell. Direnv, tmux, fzf, zoxide and the other shared CLI tools are separate (`modules/cli/`); the full home still enables them. The cache command without `--dry-run` can modify the system daemon configuration and restart the daemon.

In another Home Manager flake, add only the feature you need:

```nix
inputs.workstation-bash.url = "github:nothumancode/home?dir=modules/bash";
# In homeManagerConfiguration.modules (alongside your account configuration):
# inputs.workstation-bash.homeModules.default
```

Use `?dir=modules/<feature>` for a standalone input. From the whole flake use e.g. `imports = [ inputs.workstation.modules.homeManager.git ];`. The previous `homeModules.git` spelling still works. Update a standalone lock with e.g. `nix flake update --flake ./modules/pi`; CI checks each lock independently.

| Feature | Standalone example | What Home Manager adds |
| --- | --- | --- |
| `git` | `nix run ./modules/git -- config alias.dft` | Git settings, LFS, delta, difftastic, lazygit and gh. Personal author identity is only in the workstation. |
| `neovim` | `nix run ./modules/neovim` | Editor aliases, XDG config and EditorConfig. Both modes include plugins and language tools; agent shortcuts require those CLIs on PATH. |
| `cli` | `nix shell ./modules/cli -c tmux -V` | Persistent tool settings and shell integrations. |
| `packages` | `nix shell ./modules/packages -c wit --version` | Installs the same tools in the user profile. |
| `home-manager` | `nix run ./modules/home-manager -- --help` | Installs `rebuild`. Running it **without** `--help` switches the checkout at `~/.config/home-manager`. |

All ten packages are also available at the root by feature name, except `.#trust-caches` for `nix` and `.#rebuild` for `home-manager`.

Standalone agent packages run the upstream CLI without installing settings, injecting credentials or adding hooks. Each Home Manager adapter applies only that agent’s preset, with writable settings. Pi includes its model definitions and Open TUI defaults; its local MCP servers are opt-in (`workstation.pi.enableLocalMcp = true;` requires `wit` and `cns` on PATH). Only the full workstation enables those servers, adds Brain hooks and wraps the agent commands in Doppler.

## Neovim

`modules/neovim/profile.nix` selects every plugin, parser and language server through
`flake.lock`; nothing downloads at startup. Press **Space** and pause for the
key guide. `:Theme light`, `:Theme dark` or Space u t choose the Geist palette
and the choice survives restart; `:Theme auto` follows the terminal again.
`:checkhealth home` lists every server, formatter and tool the editor starts.

| Keys | Action |
| --- | --- |
| Space f f / f g / f w / f b / f o | Find a file, search text, grep the word, switch buffer, recent files |
| Space e / Space E / Space ? | Explore from this file or the working directory, find a keybinding |
| g d / g r r / g r i / g y / K | Definition, references, implementation, type, documentation |
| Space c a / c r / c f / c o | Code action, rename, format, organize imports |
| Space x x / x b / [d / ]d | Workspace or buffer diagnostics, previous or next diagnostic |
| Space g g / g l / g b / g h / g d | Lazygit, commits, history at cursor, changed hunks, diff overlay |
| Space a p / a c / a l / a t | Pi, Codex, Claude Code or a shell at the project root (reopens a running one) |
| Space a b / a w | Search agent history with Brain, explore a GitHub repo with WIT |
| Space u f / u F / u h / u d / u c | Format on save (buffer / all), inlay hints, diagnostic lines, sticky scope |
| af/if, ac/ic, ao/io | Function, class and block text objects; `gS` splits or joins arguments |

Ctrl-Q leaves terminal input (Esc stays with the agent). Python uses ty for
types and navigation and Ruff for lint and fixes; icons are ASCII, so no Nerd
Font is needed.

## Updates and the cache

CI builds the generation on an x86_64-linux runner and pushes it to the
`thehuman` Cachix cache.

Every Monday the **Update flake.lock** workflow opens a pull request with new
input revisions and starts a CI run on its branch, so the new generations are
cached before you merge and switch.

## Secrets

The full home launches Claude, Pi and Codex with `doppler run` in project `default`, using `dev_claude`, `dev_pi` and `dev_codex` respectively. Sign in to Doppler per machine before running those launchers. Each agent, including hooks or subprocesses it starts, can inherit the secrets in its Doppler config. Keep each config least-privileged; use `nix run .#claude` for an unwrapped Claude CLI. No secrets are fetched during evaluation, build or activation. Standalone packages and individual home modules do not inject credentials; supply your own runtime login or provider credentials.
