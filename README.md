# Home Manager

One configuration for workstations and servers: the coding agents with their
secrets, the development tools and the editor, the same everywhere. Day-to-day
commands are in [AGENTS.md](AGENTS.md).

## A machine

The flake builds one configuration: account `rodat`, home `/home/rodat`, on
x86_64-linux (WSL, native Linux, VMs). CI builds it and pushes it to the
`thehuman` cache.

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
   claude                                # /login
   gh auth login                         # github.com
   gh auth login --hostname <ghe-host>   # GitHub Enterprise, then:
   gh auth setup-git --hostname <ghe-host>
   codex login
   pi                                    # /login: OpenAI, and Vercel AI Gateway (API key)
   pi mcp login exa
   doppler login                         # optional: inject secrets by hand
   ```

   The work identity for enterprise repositories is an `includeIf` in your own
   `~/.gitconfig`; it is not part of this configuration.

Once activated, `home-manager switch -b backup` switches to the working tree.

## Use a feature without the full workstation

From this checkout, these commands use each feature’s own flake and lock file. Neither requires Home Manager:

```sh
nix run ./modules/bash                    # interactive; exit to return
nix run ./modules/nix -- --dry-run        # preview only
```

The Bash launcher reads its packaged interactive rcfile instead of your `~/.bashrc`. It provides the same Bash history, aliases, shell options, completion, WSL PATH filter and ble.sh setup as the workstation. It does not install dotfiles or change your login shell. Direnv, tmux, fzf, zoxide and the other shared CLI tools are separate (`modules/cli.nix`); the full home still enables them. The cache command without `--dry-run` can modify the system daemon configuration and restart the daemon.

In another Home Manager flake, add only the feature you need:

```nix
inputs.workstation-bash.url = "github:nothumancode/home?dir=modules/bash";
# In homeManagerConfiguration.modules (alongside your account configuration):
# inputs.workstation-bash.homeModules.default
```

Use `?dir=modules/nix` for the cache module. If you already depend on the whole workstation flake, use `homeModules.bash` or `homeModules.nix`; the corresponding packages are `.#bash` and `.#trust-caches`. The full profile follows the root input pins. For standalone upgrades run `nix flake update --flake ./modules/bash` or `nix flake update --flake ./modules/nix`; CI checks each lock independently.

## Neovim

`modules/neovim.nix` pins every plugin, parser and language server through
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

This configuration holds no secrets and no secret lookups: no launchers, no
activation steps, nothing exported to the shell. Each tool stores its own
credentials on each machine (see [A machine](#a-machine)). `doppler` is
installed for injecting secrets when you choose to, e.g.
`doppler run -p <project> -c <config> -- <command>`. Pi's Exa MCP server
signs in with OAuth, so it needs no key.
