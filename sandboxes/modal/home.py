#!/usr/bin/env python3
"""This Home Manager configuration on Modal: one image, and sandboxes from it.

    home.py build  [--rev COMMIT | --path STORE_PATH]
    home.py start  [NAME] [--mesh MESH] [--doppler] [--image IMAGE] [--volume VOLUME]
                   [--cpu N] [--memory MIB] [--hours N]
    home.py save   NAME IMAGE
    home.py stop   NAME
    home.py list
    home.py verify [--agents]

`build` runs bootstrap.sh in a Modal image build and publishes the result as the image
`home`: the `root` account of the flake at a commit (default: the HEAD of this checkout).
CI must have built that commit, because the image build only downloads: it runs on
gVisor, where Nix cannot build.

`start` creates a sandbox from the image, ready in a second or two. It is a VM
(runtime="vm"), so Nix can build in it. With --mesh it joins that cns mesh of this
machine under its own name, and you reach it like any other device: `cns shell NAME`.
`stop` terminates it and takes it out of the mesh. `save` publishes its disk as a new
image to start from later (--image). `verify` runs sandboxes/verify.sh in a throwaway
sandbox.

Secrets. No image holds one. --doppler gives the sandbox this machine's Doppler token
(`doppler configure get token --plain`) for its lifetime, and activation then logs gh
in. --mesh gives it a cns token made for it here, which lets mesh members use the
sandbox and lets the sandbox use nothing on them. `save` removes the stored logins and
the cns identity from the disk before the snapshot.

Needs the `modal` package (>= 1.6) and a Modal login; --mesh needs `cns` here.
"""

import argparse
import pathlib
import subprocess
import sys
import time

import modal

REPO = pathlib.Path(__file__).resolve().parents[2]
FLAKE = "github:nothumancode/home"
APP = "home-manager"
IMAGE = "home"
PATH = "/root/.nix-profile/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
ACTIVATE = "/root/.local/state/home-manager/gcroots/current-home/activate"
# Where a login or an identity is stored. Removed by `save`.
PRIVATE = ["/root/.config/gh/hosts.yml", "/root/.codex/auth.json", "/root/.cns"]


def local(*command: str) -> str:
    return subprocess.run(command, check=True, capture_output=True, text=True).stdout.strip()


def app() -> modal.App:
    return modal.App.lookup(APP, create_if_missing=True)


def find(name: str) -> modal.Sandbox:
    return modal.Sandbox.from_name(APP, name)


def run(sandbox: modal.Sandbox, *command: str) -> int:
    """Runs a command in the sandbox with no input, printing what it prints."""
    process = sandbox.exec(*command)
    process.stdin.write_eof()
    process.stdin.drain()
    for line in process.stdout:
        print(line, end="", flush=True)
    code = process.wait()
    print(process.stderr.read(), end="", file=sys.stderr)
    return code


def build(args: argparse.Namespace) -> None:
    # A full commit hash: Nix then fetches the flake without asking GitHub's API.
    generation = args.path or f"{FLAKE}/{args.rev or local('git', '-C', str(REPO), 'rev-parse', 'HEAD')}#root"
    started = time.time()
    image = (
        modal.Image.debian_slim()
        .apt_install("ca-certificates", "curl", "less", "procps", "xz-utils")
        .add_local_file(REPO / "bootstrap.sh", "/opt/home/bootstrap.sh", copy=True)
        .run_commands(
            f"bash /opt/home/bootstrap.sh '{generation}'",
            # What the agents would otherwise download on their first start.
            "/root/.nix-profile/bin/hm-warm",
        )
        .env({"PATH": PATH, "USER": "root", "IS_SANDBOX": "1"})
    )
    with modal.enable_output():
        built = image.build(app())
    built.publish(IMAGE)
    print(f"published {IMAGE} ({built.object_id}) from {generation} in {time.time() - started:.0f} s")


def create(args: argparse.Namespace, name: str | None, hours: float, secrets: dict[str, str]) -> modal.Sandbox:
    volume = getattr(args, "volume", None)
    return modal.Sandbox.create(
        "sleep",
        "infinity",
        app=app(),
        name=name,
        tags={"name": name, "mesh": getattr(args, "mesh", None) or ""} if name else {},
        image=modal.Image.from_name(getattr(args, "image", IMAGE)),
        secrets=[modal.Secret.from_dict(secrets)] if secrets else [],
        volumes={"/root/work": modal.Volume.from_name(volume, create_if_missing=True)} if volume else {},
        # The image is built under gVisor, where bootstrap.sh turns the build sandbox off.
        env={"NIX_CONFIG": "sandbox = true"},
        workdir="/root/work" if volume else "/root",
        timeout=int(hours * 3600),
        cpu=getattr(args, "cpu", 4),
        # A VM's memory is its fixed size, not a request.
        memory=getattr(args, "memory", 8192),
        runtime="vm",
    )


def doppler_token() -> str:
    return local("doppler", "configure", "get", "token", "--plain")


def start(args: argparse.Namespace) -> None:
    secrets = {}
    if args.doppler:
        secrets["DOPPLER_TOKEN"] = doppler_token()
    if args.mesh:
        # Members may use everything on the sandbox; it may use nothing on them.
        secrets["CNS_TOKEN"] = local("cns", "mesh", "token", args.mesh, args.name, "--allow", "all", "--limit", "none")
    started = time.time()
    sandbox = create(args, args.name, args.hours, secrets)
    if args.doppler:
        # Activation logs gh in from Doppler; the image was activated without a token.
        sandbox.exec(ACTIVATE).wait()
    if args.mesh:
        # No systemd in a sandbox: cns starts its daemon itself and joins with CNS_TOKEN.
        if run(sandbox, "cns", "up") != 0:
            sys.exit(f"cns did not start in {args.name}")
    print(f"{args.name} ({sandbox.object_id}) ready in {time.time() - started:.1f} s, for {args.hours:g} h at most")
    print(f"  shell: {f'cns shell {args.name}' if args.mesh else f'modal shell {sandbox.object_id}'}")
    print(f"  stop:  {sys.argv[0]} stop {args.name}")


def save(args: argparse.Namespace) -> None:
    sandbox = find(args.name)
    in_mesh = sandbox.get_tags().get("mesh")
    if in_mesh:
        sandbox.exec("cns", "stop").wait()
    sandbox.exec("rm", "-rf", *PRIVATE).wait()
    started = time.time()
    # ttl=None: the image is kept until it is deleted, not for the default 30 days.
    sandbox.snapshot_filesystem(timeout=600, ttl=None).publish(args.image)
    print(f"published {args.image} in {time.time() - started:.0f} s; start from it with: start NAME --image {args.image}")
    # Back to how it was: gh logged in when the sandbox has a Doppler token, cns in the mesh.
    sandbox.exec(ACTIVATE).wait()
    if in_mesh:
        run(sandbox, "cns", "up")


def stop(args: argparse.Namespace) -> None:
    sandbox = find(args.name)
    mesh = sandbox.get_tags().get("mesh")
    sandbox.terminate()
    if mesh:
        local("cns", "mesh", "remove", mesh, args.name, "--unpair")
    print(f"stopped {args.name}")


def list_(_: argparse.Namespace) -> None:
    for sandbox in modal.Sandbox.list(app_id=app().app_id):
        tags = sandbox.get_tags()
        print(sandbox.object_id, tags.get("name", ""), f"(mesh {tags['mesh']})" if tags.get("mesh") else "")


def verify(args: argparse.Namespace) -> None:
    started = time.time()
    sandbox = create(args, None, 0.5, {"DOPPLER_TOKEN": doppler_token()} if args.agents else {})
    code = 1
    try:
        print(f"sandbox {sandbox.object_id} started in {time.time() - started:.1f} s")
        # This checkout's verify.sh, as the script of `bash -c`.
        script = (REPO / "sandboxes/verify.sh").read_text()
        code = run(sandbox, "bash", "-c", script, "verify.sh", *(["--agents"] if args.agents else []))
        print(f"finished with code {code}, {time.time() - started:.1f} s after the start")
    finally:
        sandbox.terminate()
    sys.exit(code)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    commands = parser.add_subparsers(dest="action", required=True)

    def command(name: str, function) -> argparse.ArgumentParser:
        sub = commands.add_parser(name)
        sub.set_defaults(function=function)
        return sub

    sub = command("build", build)
    sub.add_argument("--rev", help="commit of the flake instead of this checkout's HEAD")
    sub.add_argument("--path", help="store path of a generation that is in the cache, instead of a commit")

    sub = command("start", start)
    sub.add_argument("name", nargs="?", default="home")
    sub.add_argument("--mesh", help="join this cns mesh, which this machine runs, as NAME")
    sub.add_argument("--doppler", action="store_true", help="give the sandbox this machine's Doppler token")
    sub.add_argument("--image", default=IMAGE, help="a named image instead of home, e.g. one made by save")
    sub.add_argument("--volume", help="mount this Modal Volume at /root/work, creating it if needed")
    sub.add_argument("--cpu", type=float, default=4)
    sub.add_argument("--memory", type=int, default=8192, help="MiB")
    sub.add_argument("--hours", type=float, default=8, help="lifetime; Modal's maximum is 24")

    sub = command("save", save)
    sub.add_argument("name")
    sub.add_argument("image", help="name to publish the snapshot as")

    command("stop", stop).add_argument("name")
    command("list", list_)
    command("verify", verify).add_argument("--agents", action="store_true", help="also ask each agent for a reply")

    args = parser.parse_args()
    args.function(args)


if __name__ == "__main__":
    main()
