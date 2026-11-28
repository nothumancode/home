#!/usr/bin/env python3
"""The agent profile as a Modal image, and sandboxes started from it.

    python sandboxes/modal/home.py build [--rev COMMIT | --path STORE_PATH]
    python sandboxes/modal/home.py run [--agents] [--vm] [-- COMMAND...]

`build` runs bootstrap.sh in a Modal image build and publishes the result as the named
image `home-agent`. Image builds and default sandboxes run on gVisor, where Nix cannot
build anything; bootstrap.sh only downloads, so it works there. `run` starts a sandbox
from the image (ready in seconds, nothing to install), runs sandboxes/verify.sh or
COMMAND in it and terminates it.

The image holds no secret. `run` reads the Doppler token of this machine
(`doppler configure get token --plain`) and passes it to the one command only.

Needs the `modal` package (>= 1.6) and a Modal login.
"""

import argparse
import pathlib
import subprocess
import sys
import time

import modal

REPO = pathlib.Path(__file__).resolve().parents[2]
APP = "home-manager"
IMAGE = "home-agent"
PATH = "/root/.nix-profile/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"


def image(bootstrap_args: list[str]) -> modal.Image:
    return (
        modal.Image.debian_slim()
        .apt_install("ca-certificates", "curl", "xz-utils")
        .add_local_file(REPO / "bootstrap.sh", "/opt/home/bootstrap.sh", copy=True)
        # --warm also downloads what the agents fetch on first start.
        .run_commands("bash /opt/home/bootstrap.sh --warm " + " ".join(bootstrap_args))
        .env({"PATH": PATH, "USER": "root", "IS_SANDBOX": "1"})
    )


def build(args: argparse.Namespace) -> None:
    bootstrap_args = []
    if args.path:
        bootstrap_args += ["--path", args.path]
    if args.rev:
        bootstrap_args += ["--rev", args.rev]
    started = time.time()
    app = modal.App.lookup(APP, create_if_missing=True)
    with modal.enable_output():
        built = image(bootstrap_args).build(app)
    built.publish(IMAGE)
    print(f"published {IMAGE} ({built.object_id}) in {time.time() - started:.0f} s")


def run(args: argparse.Namespace) -> None:
    # Without a command: this checkout's verify.sh, sent on standard input.
    command = args.command or ["bash", "-s", "--"] + (["--agents"] if args.agents else [])
    secrets = []
    if args.agents:
        token = subprocess.run(
            ["doppler", "configure", "get", "token", "--plain"],
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
        secrets = [modal.Secret.from_dict({"DOPPLER_TOKEN": token})]

    started = time.time()
    app = modal.App.lookup(APP, create_if_missing=True)
    sandbox = modal.Sandbox.create(
        "sleep",
        "infinity",
        app=app,
        image=modal.Image.from_name(IMAGE),
        timeout=1800,
        cpu=2,
        memory=4096,
        **({"runtime": "vm"} if args.vm else {}),
    )
    try:
        print(f"sandbox {sandbox.object_id} started in {time.time() - started:.1f} s")
        process = sandbox.exec(*command, secrets=secrets, timeout=1500)
        if not args.command:
            process.stdin.write((REPO / "sandboxes/verify.sh").read_text())
        process.stdin.write_eof()
        process.stdin.drain()
        for line in process.stdout:
            print(line, end="")
        code = process.wait()
        print(process.stderr.read(), end="", file=sys.stderr)
        print(f"finished with code {code}, {time.time() - started:.1f} s after the start")
    finally:
        sandbox.terminate()
    sys.exit(code)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    commands = parser.add_subparsers(dest="action", required=True)

    build_parser = commands.add_parser("build", help="build and publish the image")
    build_parser.add_argument("--rev", help="generation of this commit instead of the latest of main")
    build_parser.add_argument("--path", help="store path of the generation")
    build_parser.set_defaults(function=build)

    run_parser = commands.add_parser("run", help="run a command in a sandbox of the image")
    run_parser.add_argument("--agents", action="store_true", help="also ask each agent for a reply")
    run_parser.add_argument("--vm", action="store_true", help='use runtime="vm" (needed for Nix builds)')
    run_parser.add_argument("command", nargs="*", help="command instead of verify.sh")
    run_parser.set_defaults(function=run)

    args = parser.parse_args()
    args.function(args)


if __name__ == "__main__":
    main()
