# Home Manager

One configuration for workstations, servers and agent sandboxes. It is built once
per system, account and tier, and a machine downloads the generation built for it.
Day-to-day commands are in [AGENTS.md](AGENTS.md).

## Profiles

A profile is one Home Manager generation: `<tier>-<account>` on one system.

| Profile | Account | Home | Systems | For |
| --- | --- | --- | --- | --- |
| `full-rodat` | `rodat` | `/home/rodat` | x86_64-linux, aarch64-linux | WSL, native Linux |
| `agent-rodat` | `rodat` | `/home/rodat` | x86_64-linux, aarch64-linux | servers |
| `agent-root` | `root` | `/root` | x86_64-linux, aarch64-linux | Modal, Cloudflare, Colab, containers |
| `full-root` | `root` | `/root` | x86_64-linux, aarch64-linux | the workstation in a Modal sandbox |
| `agent-vercel` | `ubuntu` | `/vercel` | x86_64-linux, aarch64-linux | Vercel Sandbox |
| `lazy-root`, `lazy-vercel` | as above | as above | x86_64-linux, aarch64-linux | the same two, smallest start |
| `full-tomas` | `tomas` | `/Users/tomas` | aarch64-darwin | macOS |
| `agent-tomas` | `tomas` | `/Users/tomas` | aarch64-darwin | macOS, agents only |

The tiers:

- **agent** (2.6 GiB unpacked): Claude Code, Codex and Pi with their Doppler
  launchers, `gh` and git, Node, Python, uv, and the command-line tools the agents
  call (ripgrep, fd, jq, ast-grep, tmux, bubblewrap, ...).
- **lazy** (1.1 GiB): agent, but Claude Code, Codex, Pi and bun are stand-ins
  that download the real package the first time they run (`modules/lazy.nix`).
  Only what a sandbox uses is ever fetched. It pays on a slow link and costs a
  little on a fast one (numbers under [Sandboxes](#sandboxes)); a baked image or
  snapshot wants `agent`.
- **full** (5.0 GiB): agent plus the workstation: Neovim with its language
  servers, devenv and direnv, `nh`, the Nix tooling, `twg`, `jiradiff`, `modal`,
  dagu, brain and cns.

The profiles are listed in `profiles` in `flake.nix`; a module belongs to a tier
in `home.nix`. `nix build .#agent-root` builds one.

## A new machine or sandbox

```sh
curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
```

`bootstrap.sh` puts the account on the generation CI built for it:

1. Without Nix, it unpacks the official Nix binary release into `/nix` (as root,
   or with `sudo` once to create `/nix` for the account). No installer runs.
2. It looks up the store path of the profile (`agent-$USER` unless told
   otherwise) on the [`generations` branch](#updates-and-the-cache).
3. It downloads that path from the `thehuman` cache and runs its `activate`.

Nothing is evaluated and nothing is built on the machine, so it takes seconds and
it works where Nix cannot build at all (see [Why not `nix run`](#why-not-nix-run)).
Run it again, or `hm-bootstrap`, to move to the newest generation.

| Option | Effect |
| --- | --- |
| `--tier full` | the workstation profile, `full-$USER` |
| `--tier lazy` | the agents download on first use, `lazy-$USER` |
| `--profile NAME` | any profile by name |
| `--rev COMMIT` | the generation of that commit instead of the latest of `main` |
| `--path STORE_PATH` | that generation, without a lookup |
| `--warm` | also download what the agents fetch on first start (`hm-warm`: Pi's extensions, 360 MiB); for images and snapshots |
| `--build` | evaluate and build for this account instead (below) |

A command started without a login shell (most sandbox `exec` calls) needs
`PATH="$HOME/.nix-profile/bin:$PATH"`.

### Workstations

On WSL, native Linux or macOS, install Nix with a daemon first
(`curl -fsSL https://install.determinate.systems/nix | sh -s -- install`), trust
the cache once ([AGENTS.md](AGENTS.md)), then either run the bootstrap with
`--tier full` or switch from the flake:

```sh
nix run github:nothumancode/home        # the profile of $USER on this system
HM_PROFILE=agent-rodat nix run github:nothumancode/home
```

With a checkout in `~/.config/home-manager`, `hm-switch` does the same from the
working tree. `home-manager switch --flake .` and `nh home switch .` work bare
too: they find `homeConfigurations.$USER` for the system they run on.

### Another account

An account without a profile builds its own generation from the same modules:

```sh
curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash -s -- --build --tier full
```

To keep it, add the account to `profiles` in `flake.nix` (CI then builds and
publishes it), or call `mkHome` from another flake:

```nix
inputs.home.url = "github:nothumancode/home";
# ...
homeConfigurations.me = inputs.home.lib.mkHome {
  system = "x86_64-linux";
  username = "me";
  homeDirectory = "/home/me";
  tier = "full"; # or "agent"
  modules = [ ./my-extras.nix ];
};
```

## Sandboxes

Modal is the main one: the profiles are published there as images, and a sandbox
from one is ready in about a second. The other platforms have a launcher in
[`sandboxes/`](sandboxes) too. `sandboxes/verify.sh` is the check they all run:
every tool starts and, with `--agents`, Claude Code, Codex and Pi each answer a
prompt and `gh` is logged in.

### Modal

`sandboxes/modal/home.py` (needs the `modal` package, 1.6 or newer, and a Modal
login; `--help` has every option):

```sh
home.py build                       # image home-agent from the latest generation of main
home.py build --tier full           # image home-full: the workstation
home.py start dev --doppler         # a sandbox named dev, gh logged in
home.py shell dev                   # interactive shell in it
home.py exec dev -- claude -p hi    # one command in it
home.py save dev my-project         # its disk as a new image; logins removed first
home.py start dev2 --image my-project --volume my-project
home.py stop dev
```

| | Measured 2026-11-28 |
| --- | --- |
| `build` | 102 s (agent), 149 s (full); runs when main has a new generation |
| `start`, to the first command's output | 0.7 to 1.1 s; 5.7 s with `--doppler`, which activates once to log `gh` in |
| First reply of Claude Code, Codex, Pi | 3 to 4 s, 6 to 8 s, 5 to 8 s |
| `save` after a small change, and `start` from it | 3 s, 1.9 s |
| `verify --agents`: start, 12 tools, 3 agents, `gh` | 26 s |

A sandbox is always a VM (`runtime="vm"`). It starts as fast as one on gVisor,
Modal's default runtime, and Nix can build in it, with the build sandbox on, which
[it cannot under gVisor](#why-not-nix-run); the agents' own sandboxes (bubblewrap,
`codex sandbox`) work in it. Only the image build runs on gVisor, as every Modal
image build does, and it only downloads. Size is 4 CPUs and 8 GiB unless `--cpu` and
`--memory` say otherwise, and a sandbox lives for `--hours` (8; Modal's limit is
24). What should outlive it goes in a volume (`--volume NAME`, mounted at
`/root/work`, the working directory) or in an image made by `save`.

A running sandbox moves to another generation with `hm-bootstrap` (3 s measured);
`start` says when main has one the image does not. To have CI rebuild the images
after each merge, set the repository variable `MODAL_IMAGES` to `true` and the
secrets `MODAL_TOKEN_ID` and `MODAL_TOKEN_SECRET`.

`start --doppler` puts this machine's Doppler token in the sandbox's environment
for its lifetime, as `doppler login` would on a workstation; `--secret NAME` takes
it from a Modal Secret instead (`modal secret create NAME DOPPLER_TOKEN=...`).
Without either, `exec --doppler` gives it to one command.

### Other platforms

| Platform | Account | Bake | Start from it |
| --- | --- | --- | --- |
| Vercel Sandbox | `ubuntu` (`/vercel`) | `sandboxes/vercel/home.sh build` (snapshot, 61 s) | `... home.sh run SNAPSHOT [--agents]` |
| Cloudflare | `root` | `python sandboxes/cloudflare/home.py deploy`, then `build NAME` (snapshot, 144 s) | `... home.py run NAME --snapshot ID [--agents]` |
| Google Colab | `root` | none | the bootstrap line in a cell |

Measured on 2026-11-28 with the agent profile; `main` before this layout is the
comparison:

| | Before | Now |
| --- | --- | --- |
| Modal, default runtime (gVisor) | fails: the installer and every Nix build die | 11 s from a bare container to an activated profile |
| Modal, `runtime="vm"` | 30 s (install 4 s, `nix run` 26 s) | 1 s from the image, Nix builds included |
| Vercel Sandbox, bare Ubuntu image | not possible as documented | 20 s |
| Cloudflare container, managed Debian image | not covered | 58 s |
| Downloaded and unpacked | 5.2 GiB | 2.6 GiB (agent), 5.0 GiB (full) |
| Pi's first start | 28 s | 3 s after `--warm` |
| Evaluation and builds on the machine | flake fetch, evaluation, two builds | none |

Without a baked image, the bootstrap line itself is the whole setup, at the cost
above per sandbox. There the `lazy` tier trades download now for download on
first use. From a bare container to Claude Code's first reply:

| | `agent` | `lazy` |
| --- | --- | --- |
| Modal (gVisor) | 12 s + 2 s | 11 s + 7 s |
| Cloudflare | 65 s + 5 s | 42 s + 9 s |
| Store after that reply | 2.6 GiB | 1.5 GiB |

So `lazy` is worth it on Cloudflare (19 s sooner) and not on Modal (3 s later).

In a Colab cell (not run on Colab itself; CI runs the same steps as root in an
`ubuntu:22.04` container, Colab's base):

```python
!curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
import os; os.environ["PATH"] = "/root/.nix-profile/bin:" + os.environ["PATH"]
```

### Secrets in a sandbox

An image or snapshot holds no secret: build it without `DOPPLER_TOKEN`. Give the
token to the commands that need it, through the platform's per-command mechanism,
as the launchers do (`modal.Secret.from_dict` on `exec`, standard input on
Vercel, the `env` of one `exec` on Cloudflare), or to one sandbox when it is
created (`home.py start --doppler` on Modal). Each agent launcher then reads
its own Doppler config ([Secrets](#secrets)).

`gh` is logged in by activation. A sandbox from an image was activated without a
token, so run it once more with one; it takes two seconds:

```sh
DOPPLER_TOKEN=... ~/.local/state/home-manager/gcroots/current-home/activate
```

Headless `gh` keeps its token in plain text in `~/.config/gh/hosts.yml`, and
Codex keeps its login in `~/.codex/auth.json`: log in in the running sandbox,
never before a snapshot. `home.py save` on Modal removes both first.

### Why not `nix run`

Modal builds images and runs default sandboxes on gVisor. There, reading a
pseudo-terminal before its other end is open fails where Linux waits, and Nix
does exactly that when it starts a builder
([gVisor #13738](https://github.com/google/gvisor/issues/13738); fixed upstream
on 2026-11-24, not yet on Modal). So every derivation build fails with
`unexpected EOF reading a line`, and so do the Nix installers, which build a
profile. Downloads from a cache are unaffected, which is all `bootstrap.sh` does.
`nix run github:nothumancode/home` evaluates and builds a wrapper first; use it on
workstations, or on Modal with `runtime="vm"`, which `home.py start` uses.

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

CI builds every profile on a native runner per system (x86_64-linux,
aarch64-linux, aarch64-darwin), pushes the results to the `thehuman` Cachix cache
and then proves them: `bootstrap.sh` in bare Debian and Ubuntu containers as
root, and `bootstrap.sh --build` for the runner's own account on Linux and macOS.

The store path of every profile is then written to the
[`generations`](https://github.com/nothumancode/home/tree/generations) branch,
which is where `bootstrap.sh` looks:

- `by-rev/<commit>/<system>/<profile>` for every build (pull requests from this
  repository included), so `--rev <commit>` tests a branch before it merges;
- `latest/<system>/<profile>` for `main`, whose paths are also pinned in Cachix
  (the last three per profile) so the cache keeps them.

Every Monday the **Update flake.lock** workflow opens a pull request with new
input revisions and starts a CI run on its branch, so the new generations are
cached before you merge and run `hm-switch` or the bootstrap.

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
| `twg` (full tier) | `tools`/`atlassian` |
| `modal` (full tier) | `tools`/`modal` |
| `hm-switch --push` (`cachix push`, full tier) | `tools`/`nix` |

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
it already has and prints how to fix it. A fresh machine or sandbox therefore
needs only Doppler access for its first activation:

```sh
read -rs DOPPLER_TOKEN; export DOPPLER_TOKEN
curl -fsSL https://raw.githubusercontent.com/nothumancode/home/main/bootstrap.sh | bash
```

Over SSH, send a service account token that can read `tools`/`gh` and
`tools`/`ghe` (not your personal CLI token; a service token reaches only one config)
on stdin, to keep it out of shell history and the process list:

```sh
read -rs DOPPLER_TOKEN; printf '%s\n' "$DOPPLER_TOKEN" | ssh host \
  'read -r DOPPLER_TOKEN; export DOPPLER_TOKEN; nix run --refresh github:nothumancode/home'
```

After rotating a GitHub token in Doppler, run the switch again.
