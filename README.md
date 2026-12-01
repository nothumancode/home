# Home Manager

One configuration for workstations and servers: the coding agents with their
secrets, the development tools and the editor, the same everywhere. Day-to-day
commands are in [AGENTS.md](AGENTS.md).

## A machine

The flake builds one configuration for three accounts, `rodat` (`/home/rodat`), `cua`
(`/home/cua`) and `root` (`/root`), on x86_64-linux and aarch64-linux: WSL, native
Linux, VMs and containers. CI builds the six generations, pushes them to the `thehuman`
cache and records their store paths on the `generations` branch.

On a new machine, as the account to set up:

```sh
curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
```

It needs `curl`, and `sudo` unless you are root or the machine already trusts the
caches ([A base image](#a-base-image)). It downloads about 1.5 GB. [bootstrap.sh](bootstrap.sh):

1. Installs Determinate Nix when the machine has none.
2. Makes the Nix daemon trust the binary caches, before anything is fetched.
3. Downloads the generation CI built for the head of `main`. Nothing is evaluated or
   built on the machine. While CI is still building the head, it takes the newest
   generation CI built on `main` and says so. When the caches have none, it says what the
   machine would have to build and asks first; without a terminal it stops, unless you
   passed `--build`.
4. Activates it, keeping files that are in the way as `*.backup`.
5. Clones this repository to `~/.config/home-manager`.
6. Runs [`logins`](#logins) and offers to run each missing login.

Running it again is safe: every step checks what is already there. To set up a branch or
a commit instead of `main`, end the command with `| bash -s -- --ref BRANCH`.

Once activated, `home-manager switch -b backup` switches to the working tree of
`~/.config/home-manager`.

### Logins

Nothing logs in automatically. `logins` lists what the tools need on this machine,
whether each is done, and the command for each missing one; `logins --setup` offers to run
them in turn. Every command shows a link and a code, so none needs a browser on the
machine.

| Login | Needed by | Command |
| --- | --- | --- |
| Doppler | `pi` and `codex`: both start through `doppler run` ([Secrets](#secrets)) | `doppler login` |
| Claude Code | `claude` | `claude auth login` |
| GitHub | git over HTTPS to github.com (`gh` is the credential helper) and `gh` | `gh auth login --hostname github.com --git-protocol https --web` |
| Pi (radius) | the `radius/*` models and the radius MCP server | `pi auth login radius --no-browser` |
| cns | reaching this machine from your other devices | `cns pair` |
| Codex account | optional: only OpenAI's own provider | `codex login --device-auth` |

For GitHub Enterprise: `gh auth login --hostname <ghe-host>`, then
`gh auth setup-git --hostname <ghe-host>`. The work identity for enterprise repositories
is an `includeIf` in your own `~/.gitconfig`; it is not part of this configuration.

### A base image

An image that already has Determinate Nix needs these lines in
`/etc/nix/nix.custom.conf` (the installer takes each as an `--extra-conf`). The
bootstrap then needs no root, and it takes under 20 s on a fast link:

```
extra-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://cache.numtide.com
extra-trusted-substituters = https://thehuman.cachix.org https://nixpkgs-python.cachix.org https://devenv.cachix.org https://cache.numtide.com
extra-trusted-public-keys = thehuman.cachix.org-1:5e++Y7TlcHLBOmHnqv1bmgUp0QuFJn+XCzN/V0Y5/6w= nixpkgs-python.cachix.org-1:hxjI7pFxTyuTHn2NkvWCrAUcNZLNS3ZAvfYNuYifcEU= devenv.cachix.org-1:w1cLUi8dv3hnoSPGAuibQv+f9TZLr6cv/Hm9XgU50cw= niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=
```

All three lines matter. With only the two `trusted` ones, the daemon accepts the caches
but nothing asks for them until the first activation has written
`~/.config/nix/nix.conf`, so a first `home-manager switch` builds everything, Codex
included. A host that is already set up takes a changed list with `trust-caches`.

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

On every push to `main` and every pull request from this repository, CI builds the
generations of the three accounts on an x86_64-linux and an aarch64-linux runner and
pushes them to the `thehuman` Cachix cache. It then writes their store paths to the
`generations` branch (`revs/COMMIT/SYSTEM`, and `refs/BRANCH/SYSTEM` for the head of a
branch), which is all `bootstrap.sh` reads to find a generation. Last, it sets up fresh
hosts with `tests/bootstrap.sh`, one per account, and fails when a host builds anything
itself. Leave the `generations` branch to CI.

Every Monday the **Update flake.lock** workflow opens a pull request with new
input revisions and starts a CI run on its branch, so the new generations are
cached before you merge and switch.

## Secrets

This configuration holds no secret, and activation fetches none: it makes no network
call and logs nothing in. Two tools read secrets when they start. `pi` and `codex` are
wrappers that run the agent through `doppler run` (project `default`, configs `dev_pi`
and `dev_codex`), which puts the gateway keys their settings name into the environment
(`CODEX_GATEWAY_TOKEN` for Pi, `CHATGPT_GATEWAY_TOKEN` for Codex). So both need
`doppler login` once per machine, from an account that can read those two configs;
without it they stop and say so. Every other tool stores its own credentials on each
machine ([Logins](#logins)).
