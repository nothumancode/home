#!/usr/bin/env python3
"""This Home Manager configuration on Modal: images of the profiles, and sandboxes from them.

    home.py build  [--tier agent|full] [--rev COMMIT | --path STORE_PATH]
    home.py start  [NAME] [--tier agent|full] [--image IMAGE] [--doppler | --secret SECRET]
                   [--volume VOLUME] [--gvisor] [--cpu N] [--memory MIB] [--hours N]
    home.py exec   NAME [--doppler] -- COMMAND...
    home.py shell  NAME
    home.py save   NAME IMAGE [--keep-logins]
    home.py stop   NAME
    home.py list
    home.py verify [--tier agent|full] [--agents] [--gvisor]

`build` runs bootstrap.sh in a Modal image build and publishes the result as the named
image `home-agent` or `home-full`. The image build runs on gVisor, where Nix cannot build
anything; bootstrap.sh only downloads, so it works there. Without --rev or --path it takes
the latest generation of main, and Modal reuses the image until main has a new one.

`start` creates a sandbox from an image: ready in about a second, nothing to install. It
runs as a VM (runtime="vm") unless --gvisor is given: a VM starts as fast, and Nix can
build in it, which it cannot under gVisor. `shell` opens an interactive shell in it,
`exec` runs one command, `save` snapshots its disk as a new named image to start from
later, `stop` terminates it. `verify` runs sandboxes/verify.sh in a throwaway sandbox.

Secrets. No image holds one. `exec --doppler` gives the Doppler token of this machine
(`doppler configure get token --plain`) to that one command. `start --doppler` gives it
to the whole sandbox for its lifetime, so interactive shells have it too; `start --secret
NAME` does the same from a Modal Secret holding DOPPLER_TOKEN. With either, `start` runs
activation once, which logs gh in. `save` removes the stored logins from the disk before
the snapshot unless --keep-logins is given.

Needs the `modal` package (>= 1.6) and a Modal login.
"""

import argparse
import os
import pathlib
import subprocess
import sys
import time
import urllib.error
import urllib.request

import modal

REPO = pathlib.Path(__file__).resolve().parents[2]
APP = "home-manager"
GENERATIONS = "https://raw.githubusercontent.com/nothumancode/home/generations"
PATH = "/root/.nix-profile/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
ACTIVATE = "/root/.local/state/home-manager/gcroots/current-home/activate"
# Where the image records the commit of its generation.
REV_FILE = "/opt/home/rev"
# Files in which a login is stored. Removed by `save`.
LOGINS = [
    "/root/.config/gh/hosts.yml",
    "/root/.codex/auth.json",
]


def image_name(tier: str) -> str:
    return f"home-{tier}"


def app() -> modal.App:
    return modal.App.lookup(APP, create_if_missing=True)


def doppler_secret() -> modal.Secret:
    token = subprocess.run(
        ["doppler", "configure", "get", "token", "--plain"], check=True, capture_output=True, text=True
    ).stdout.strip()
    return modal.Secret.from_dict({"DOPPLER_TOKEN": token})


def latest_rev() -> str | None:
    """The commit of main whose generations CI published last."""
    try:
        return urllib.request.urlopen(f"{GENERATIONS}/latest/rev", timeout=10).read().decode().strip()
    except (urllib.error.URLError, TimeoutError):
        return None


def find(name: str) -> modal.Sandbox:
    return modal.Sandbox.from_name(APP, name)


def output_of(sandbox: modal.Sandbox, *command: str) -> str:
    process = sandbox.exec(*command)
    text = process.stdout.read()
    process.wait()
    return text.strip()


def stream(process) -> int:
    for line in process.stdout:
        print(line, end="", flush=True)
    code = process.wait()
    print(process.stderr.read(), end="", file=sys.stderr)
    return code


def build(args: argparse.Namespace) -> None:
    if args.path:
        source, label = ["--path", args.path], args.path
    else:
        # Naming the commit makes Modal rebuild exactly when main has a new generation.
        rev = args.rev or latest_rev()
        if not rev:
            sys.exit(f"no {GENERATIONS}/latest/rev: give --rev or --path")
        source, label = ["--rev", rev], rev
    started = time.time()
    image = (
        modal.Image.debian_slim()
        .apt_install("ca-certificates", "curl", "less", "procps", "xz-utils")
        .add_local_file(REPO / "bootstrap.sh", "/opt/home/bootstrap.sh", copy=True)
        # --warm also downloads what the agents fetch on first start.
        .run_commands(
            f"bash /opt/home/bootstrap.sh --warm --tier {args.tier} {' '.join(source)}",
            f"echo {label} > {REV_FILE}",
        )
        .env({"PATH": PATH, "USER": "root", "IS_SANDBOX": "1"})
    )
    with modal.enable_output():
        built = image.build(app())
    built.publish(image_name(args.tier))
    print(f"published {image_name(args.tier)} ({built.object_id}) in {time.time() - started:.0f} s")


def create(args: argparse.Namespace, name: str | None, hours: float) -> modal.Sandbox:
    secrets = []
    if getattr(args, "doppler", False):
        secrets.append(doppler_secret())
    if getattr(args, "secret", None):
        secrets.append(modal.Secret.from_name(args.secret))
    volumes = {}
    if getattr(args, "volume", None):
        volumes["/root/work"] = modal.Volume.from_name(args.volume, create_if_missing=True)
    image = getattr(args, "image", None) or image_name(args.tier)
    return modal.Sandbox.create(
        "sleep",
        "infinity",
        app=app(),
        name=name,
        tags={"name": name} if name else {},
        image=modal.Image.from_name(image),
        secrets=secrets,
        volumes=volumes,
        # The image is built under gVisor, where bootstrap.sh turns the build sandbox off.
        env={} if args.gvisor else {"NIX_CONFIG": "sandbox = true"},
        workdir="/root/work" if volumes else "/root",
        timeout=int(hours * 3600),
        cpu=getattr(args, "cpu", 4),
        # A VM's memory is its fixed size; under gVisor it is a request.
        memory=getattr(args, "memory", 8192),
        runtime="gvisor" if args.gvisor else "vm",
    )


def start(args: argparse.Namespace) -> None:
    started = time.time()
    sandbox = create(args, args.name, args.hours)
    if args.doppler or args.secret:
        # Activation logs gh in from Doppler; the image was activated without a token.
        sandbox.exec(ACTIVATE).wait()
    rev = output_of(sandbox, "cat", REV_FILE)
    print(f"{args.name} ({sandbox.object_id}) ready in {time.time() - started:.1f} s, for {args.hours:g} h at most")
    print(f"  shell: {sys.argv[0]} shell {args.name}")
    print(f"  stop:  {sys.argv[0]} stop {args.name}")
    newest = latest_rev()
    if newest and not args.image and rev not in (newest, ""):
        print(f"  main has a newer generation ({newest[:8]}) than this image: `build` updates the image,")
        print("  `hm-bootstrap` in the sandbox updates only this sandbox")


def exec_(args: argparse.Namespace) -> None:
    secrets = [doppler_secret()] if args.doppler else []
    process = find(args.name).exec(*args.command, secrets=secrets)
    process.stdin.write_eof()
    process.stdin.drain()
    sys.exit(stream(process))


def shell(args: argparse.Namespace) -> None:
    os.execvp("modal", ["modal", "shell", find(args.name).object_id])


def save(args: argparse.Namespace) -> None:
    sandbox = find(args.name)
    if not args.keep_logins:
        sandbox.exec("rm", "-rf", *LOGINS).wait()
    started = time.time()
    # ttl=None: the image is kept until it is deleted, not for the default 30 days.
    sandbox.snapshot_filesystem(timeout=600, ttl=None).publish(args.image)
    print(f"published {args.image} in {time.time() - started:.0f} s; start from it with: start NAME --image {args.image}")
    if not args.keep_logins:
        # Brings the gh login back when the sandbox has a Doppler token.
        sandbox.exec(ACTIVATE).wait()


def stop(args: argparse.Namespace) -> None:
    find(args.name).terminate()
    print(f"stopped {args.name}")


def list_(_: argparse.Namespace) -> None:
    for sandbox in modal.Sandbox.list(app_id=app().app_id):
        print(sandbox.object_id, sandbox.get_tags().get("name", ""))


def verify(args: argparse.Namespace) -> None:
    started = time.time()
    sandbox = create(args, None, 0.5)
    code = 1
    try:
        print(f"sandbox {sandbox.object_id} started in {time.time() - started:.1f} s")
        # This checkout's verify.sh, on standard input; the token only for this command.
        process = sandbox.exec(
            "bash", "-s", "--", *(["--agents"] if args.agents else []), secrets=[doppler_secret()] if args.agents else []
        )
        process.stdin.write((REPO / "sandboxes/verify.sh").read_text())
        process.stdin.write_eof()
        process.stdin.drain()
        code = stream(process)
        print(f"finished with code {code}, {time.time() - started:.1f} s after the start")
    finally:
        sandbox.terminate()
    sys.exit(code)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="action", required=True)

    def command(name: str, function, tier: bool = False, runtime: bool = False) -> argparse.ArgumentParser:
        sub = commands.add_parser(name)
        sub.set_defaults(function=function)
        if tier:
            sub.add_argument("--tier", choices=["agent", "full"], default="agent")
        if runtime:
            sub.add_argument("--gvisor", action="store_true", help="gVisor instead of a VM (Nix cannot build there)")
        return sub

    sub = command("build", build, tier=True)
    sub.add_argument("--rev", help="generation of this commit instead of the latest of main")
    sub.add_argument("--path", help="store path of the generation")

    sub = command("start", start, tier=True, runtime=True)
    sub.add_argument("name", nargs="?", default="home")
    sub.add_argument("--image", help="a named image instead of home-TIER, e.g. one made by save")
    sub.add_argument("--doppler", action="store_true", help="give the sandbox this machine's Doppler token")
    sub.add_argument("--secret", help="give the sandbox this Modal Secret (holding DOPPLER_TOKEN)")
    sub.add_argument("--volume", help="mount this Modal Volume at /root/work, creating it if needed")
    sub.add_argument("--cpu", type=float, default=4)
    sub.add_argument("--memory", type=int, default=8192, help="MiB")
    sub.add_argument("--hours", type=float, default=8, help="lifetime; Modal's maximum is 24")

    sub = command("exec", exec_)
    sub.add_argument("name")
    sub.add_argument("--doppler", action="store_true", help="give this command this machine's Doppler token")
    sub.add_argument("command", nargs="+")

    command("shell", shell).add_argument("name")

    sub = command("save", save)
    sub.add_argument("name")
    sub.add_argument("image", help="name to publish the snapshot as")
    sub.add_argument("--keep-logins", action="store_true", help="do not remove stored logins first")

    command("stop", stop).add_argument("name")
    command("list", list_)

    sub = command("verify", verify, tier=True, runtime=True)
    sub.add_argument("--agents", action="store_true", help="also ask each agent for a reply")

    args = parser.parse_args()
    args.function(args)


if __name__ == "__main__":
    main()
