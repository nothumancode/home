# Home Manager

One configuration for workstations, servers and agent sandboxes: the coding agents
with their secrets, the development tools and the editor, the same everywhere.
Day-to-day commands are in [AGENTS.md](AGENTS.md).

## Accounts

The flake builds the configuration for these accounts (`accounts` in `flake.nix`);
CI builds each one and pushes it to the `thehuman` cache.

| Account | Home | System | For |
| --- | --- | --- | --- |
| `rodat` | `/home/rodat` | x86_64-linux | WSL, native Linux |
| `tomas` | `/Users/tomas` | aarch64-darwin | macOS |
| `root` | `/root` | x86_64-linux | sandboxes: the Modal image |

`nix build .#root` builds one (4.9 GiB unpacked). Project tools that are not
needed on every machine are not in it: `twg` and `jiradiff` are downloaded from
the cache the first time they run, 5 s for both (`firstUse.packages`,
`modules/first-use.nix`).

## A workstation

On WSL, native Linux or macOS, install Nix with a daemon
(`curl -fsSL https://install.determinate.systems/nix | sh -s -- install`), trust
the cache once ([AGENTS.md](AGENTS.md)), then:

```sh
nix run github:nothumancode/home        # switches $USER on this system
```

With a checkout in `~/.config/home-manager`, `hm-switch` does the same from the
working tree. `home-manager switch --flake .` and `nh home switch .` work bare
too: they find `homeConfigurations.$USER` for the system they run on.

Another account adds itself to `accounts` in `flake.nix`, or calls `mkHome` from
its own flake:

```nix
inputs.home.url = "github:nothumancode/home";
# ...
homeConfigurations.me = inputs.home.lib.mkHome {
  system = "x86_64-linux";
  username = "me";
  homeDirectory = "/home/me";
  modules = [ ./my-extras.nix ];
};
```

## Sandboxes on Modal

`sandboxes/modal/home.py` keeps one image, `home`, with the `root` account
activated, and starts sandboxes from it. It needs the `modal` package (1.6 or
newer), a Modal login and, for `--mesh`, `cns` on this machine.

```sh
home.py build                              # the image, from this checkout's HEAD
home.py start dev --mesh home --doppler    # a sandbox named dev, in the cns mesh home
cns shell dev                              # reach it like any other device
cns run dev -- claude -p hi
home.py save dev my-project                # its disk as a new image
home.py start dev2 --image my-project --volume my-project --mesh home
home.py stop dev                           # terminates it and takes it out of the mesh
```

| | Measured 2026-11-28 |
| --- | --- |
| `build` | 183 s: 46 s to evaluate the flake, 23 s to download, the rest Pi's extensions and the image itself |
| `start` | 0.7 s; 8.5 s with `--doppler` and `--mesh` (activation logs `gh` in, cns joins the mesh) |
| A command over cns, from a laptop | 1.9 s |
| First reply of Claude Code, Codex, Pi | 3 s, 5 s, 6 s |
| `save`, and `start` from the saved image | 4 s, 0.6 s |
| `verify --agents`: start, 14 tools, 3 agents, `gh` | 27 s |
| `nix run github:nothumancode/home` in a running sandbox | 13 s |

On `main` before this, the same configuration took 30 s to install in a Modal VM
and could not be installed at all on Modal's default runtime.

- **`--mesh MESH`** makes a cns token for the sandbox on this machine, which must
  run the mesh, and starts the cns daemon in the sandbox with it. Members of the
  mesh may use everything on the sandbox; the sandbox may use nothing on them.
  `stop` removes it from the mesh. A sandbox that ran out of time stays listed:
  `cns mesh remove MESH NAME --unpair`.
- **`--doppler`** puts this machine's Doppler token in the sandbox's environment
  for its lifetime, as `doppler login` would on a workstation. Activation then
  logs `gh` in, and every agent launcher reads its own Doppler config
  ([Secrets](#secrets)).
- **`--volume NAME`** mounts a Modal Volume at `/root/work`, the working
  directory. What should outlive a sandbox goes there or in an image made by
  `save`, which first removes the stored logins (`~/.config/gh/hosts.yml`,
  `~/.codex/auth.json`) and the cns identity. No image holds a secret.
- A sandbox is a VM (`runtime="vm"`) with 4 CPUs and 8 GiB unless `--cpu` and
  `--memory` say otherwise, and lives for `--hours` (8; Modal's limit is 24). Nix
  builds in it, with its build sandbox on, and the agents' own sandboxes
  (bubblewrap, `codex sandbox`) work.

`sandboxes/verify.sh` is the check: every tool starts and, with `--agents`,
Claude Code, Codex and Pi each answer a prompt and `gh` is logged in.

### Why an image, and why `bootstrap.sh`

Modal builds images on gVisor. There, reading a pseudo-terminal before its other
end is open fails where Linux waits, and Nix does exactly that when it starts a
builder ([gVisor #13738](https://github.com/google/gvisor/issues/13738); fixed
upstream on 2026-11-24, not yet on Modal). So every derivation build fails with
`unexpected EOF reading a line`, and so do the Nix installers, which build a
profile. Evaluation and downloads from a cache are unaffected, and that is all
[`bootstrap.sh`](bootstrap.sh) does: it unpacks the Nix binary release, evaluates
`github:nothumancode/home/<commit>#root`, downloads that store path and runs its
`activate`. It works in any x86_64 Linux container that runs as root:

```sh
curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
```

The commit must be in the cache, which CI does for `main` and for pull requests.
To have CI also rebuild the image after each merge, set the repository variable
`MODAL_IMAGES` to `true` and the secrets `MODAL_TOKEN_ID` and `MODAL_TOKEN_SECRET`.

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

CI builds every account on a native runner per system (x86_64-linux,
aarch64-darwin) and pushes the results, and the packages downloaded on first
use, to the `thehuman` Cachix cache. It then runs `bootstrap.sh` for that commit
in a bare Debian container and `sandboxes/verify.sh` in it.

Every Monday the **Update flake.lock** workflow opens a pull request with new
input revisions and starts a CI run on its branch, so the new generations are
cached before you merge and run `hm-switch` or `home.py build`.

## Secrets

Every secret comes from Doppler, through the `doppler` CLI with whatever auth
you give it: `doppler login`, or a `DOPPLER_TOKEN` in the environment. The
launchers, the synced logins and the shell integration below come from
[`github:thehumanworks/doppler-nix`](https://github.com/thehumanworks/doppler-nix)
(the `programs.doppler` module in `modules/doppler.nix`), which project flakes
can use too. Nothing exports secrets into the shell here. Each command that
needs credentials is a launcher for its own Doppler config, and gets all of that
config's secrets:

| Command | Doppler project/config |
| --- | --- |
| `claude` | `agents`/`claude-code` |
| `pi` | `agents`/`pi` |
| `codex` | `agents`/`codex` |
| `twg` | `tools`/`atlassian` |
| `jiradiff` | `vault`/`prd` |
| `modal` | `tools`/`modal` |
| `hm-switch --push` (`cachix push`) | `tools`/`nix` |

Without Doppler auth a launcher starts the command without secrets, so a login
the tool stored itself still works. A bare `doppler run` or `doppler secrets`
uses `global`/`lf` (set in `modules/doppler.nix`), for example
`doppler run -- cachix push thehuman <path>`. With a service account token,
give the account read access to every project above, and write access to
`agents`/`pi` and `agents`/`codex` (below).

A project gets its own secrets from its own Doppler config, not from this
configuration: `use doppler PROJECT CONFIG` in its `.envrc` (direnv), or
`dopplerLib.shellHook` and `dopplerLib.withSecrets` in its flake (see the
doppler-nix README).

`pi` and `codex` also share their logins across machines, each through one
secret. The logic is doppler-nix's standalone script `doppler-auth-sync` (on
PATH after a switch; `doppler-auth-sync --help`); the Nix launchers only call
it (`dopplerLib.withSyncedFile`):

| Command | Login file | Secret | Newer copy | After exit |
| --- | --- | --- | --- | --- |
| `pi` | `~/.pi/agent/auth.json` | `PI_AUTH_JSON` | per provider, later `expires` | deleted |
| `codex` | `~/.codex/auth.json` | `CODEX_AUTH_JSON` | whole file, later `last_refresh` | kept (its app-server and IDE extensions read it) |

Without Nix, take `scripts/doppler-auth-sync` from the doppler-nix repository;
it needs bash 4.2+, jq 1.6+, `flock` (util-linux), coreutils and the Doppler
CLI:

```sh
alias pi='doppler-auth-sync --preset pi -- command pi'
alias codex='doppler-auth-sync --preset codex -- command codex'
```

Before the tool starts, credentials that are newer in Doppler are merged into
the file; after it exits (Ctrl-C included), the secret is read again and written
back only if something is newer locally. An API key, which has no time, wins
only if it changed during the run. The secret holds
`{"<envelope>": <auth.json>, "meta": {"lastRefreshed": <ms>}}` (`piAuthJson`,
`codexAuthJson`), e.g.
`doppler secrets get PI_AUTH_JSON -p agents -c pi --raw --plain | jq .piAuthJson`.
To set one up, paste the tool's `auth.json` into the secret as it is: the first
exit wraps it. With `--remove-on-exit` (Pi), once the write-back succeeds, the
last session on the machine to exit deletes the file; other sessions still
running keep it.
When Doppler is unreachable at exit, the file stays and is written back after
the next run. Logging out does not sync: remove the login in Doppler as well.

GitHub logins happen at activation. Each switch reads one Doppler config per
host and stores the tokens in `gh`'s own credential store, so `gh` and git need
no Doppler afterwards. Both configs use `gh`'s own names, so
`doppler run -p tools -c ghe -- gh ...` also works on its own. Keep them out of
`global`/`lf`: both define `GH_TOKEN`, and `gh` uses that one variable for
`github.com` and `*.ghe.com` alike, ahead of the stored logins.

| Doppler config | Secrets | Effect |
| --- | --- | --- |
| `tools`/`gh` | `GH_TOKEN` (+ `GH_HOST`, default `github.com`) | logs in to `github.com` |
| `tools`/`ghe` | `GH_HOST` + `GH_TOKEN` | logs in to the enterprise host and writes its git credential helper (`~/.config/git/enterprise.gitconfig`) |
| `tools`/`ghe` | `GH_HOST` alone | writes the git config for a host you already logged in to by hand |
| `tools`/`ghe` | `GIT_USER_NAME`, `GIT_USER_EMAIL` | the git identity for repositories on the enterprise host (`~/.config/git/enterprise-identity.gitconfig`) |

If Doppler is not logged in or not reachable, the switch goes on with the logins
it already has and prints how to fix it. A fresh machine therefore needs only
Doppler access for its first activation: `doppler login`, or a `DOPPLER_TOKEN` in
the environment of the switch.

Over SSH, send a service account token that can read `tools`/`gh` and
`tools`/`ghe` (not your personal CLI token; a service token reaches only one config)
on stdin, to keep it out of shell history and the process list:

```sh
read -rs DOPPLER_TOKEN; printf '%s\n' "$DOPPLER_TOKEN" | ssh host \
  'read -r DOPPLER_TOKEN; export DOPPLER_TOKEN; nix run --refresh github:nothumancode/home'
```

After rotating a GitHub token in Doppler, run the switch again.
