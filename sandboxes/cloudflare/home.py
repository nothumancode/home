#!/usr/bin/env python3
"""The agent profile in Cloudflare containers, through the Worker in this directory.

    python sandboxes/cloudflare/home.py deploy
    python sandboxes/cloudflare/home.py build NAME [--rev COMMIT | --path STORE_PATH]
    python sandboxes/cloudflare/home.py run NAME [--snapshot ID] [--agents]
    python sandboxes/cloudflare/home.py destroy NAME
    python sandboxes/cloudflare/home.py teardown

`deploy` publishes the Worker and protects it with a random token (kept in .admin-token
here, ignored by git). `build` starts the container NAME from Cloudflare's Debian image,
runs bootstrap.sh in it and snapshots its disk; it prints the snapshot ID. `run` starts
NAME (from a snapshot when given) and runs verify.sh. `destroy` stops one container;
`teardown` deletes the Worker.

No image or snapshot holds a secret. `run --agents` sends the Doppler token of this
machine (`doppler configure get token --plain`) as the environment of the one command.

Needs Node (npx wrangler), curl, a Cloudflare login (`wrangler login` or
CLOUDFLARE_API_TOKEN) and the Workers Paid plan.
"""

import json
import os
import pathlib
import re
import secrets
import subprocess
import sys
import tempfile
import time

HERE = pathlib.Path(__file__).resolve().parent
REPO = HERE.parents[1]
WRANGLER = ["npx", "--yes", "wrangler@4"]
TOKEN_FILE = HERE / ".admin-token"
URL_FILE = HERE / ".url"


def wrangler(*args: str, stdin: str | None = None) -> str:
    result = subprocess.run([*WRANGLER, *args], cwd=HERE, input=stdin, capture_output=True, text=True)
    if result.returncode:
        sys.exit(result.stdout + result.stderr)
    return result.stdout


def deploy() -> None:
    url = re.search(r"https://\S+\.workers\.dev", wrangler("deploy"))
    if not url:
        sys.exit("wrangler deploy printed no workers.dev URL")
    URL_FILE.write_text(url.group(0) + "\n")
    if not TOKEN_FILE.exists():
        TOKEN_FILE.touch(mode=0o600)
        TOKEN_FILE.write_text(secrets.token_urlsafe(32) + "\n")
    wrangler("secret", "put", "ADMIN_TOKEN", stdin=TOKEN_FILE.read_text().strip())
    print(f"deployed {url.group(0)} (a new workers.dev URL takes about 20 s to answer)")


def post(name: str, action: str, body: dict) -> dict:
    """Calls the Worker with curl: the request and the token stay out of command lines."""
    if not URL_FILE.exists():
        sys.exit("run `home.py deploy` first")
    with tempfile.TemporaryDirectory() as directory:
        os.chmod(directory, 0o700)
        headers, data = pathlib.Path(directory, "headers"), pathlib.Path(directory, "body")
        headers.write_text(f"Authorization: Bearer {TOKEN_FILE.read_text().strip()}\nContent-Type: application/json\n")
        data.write_text(json.dumps(body))
        result = subprocess.run(
            ["curl", "-sS", "--max-time", "1700", "-X", "POST", "-H", f"@{headers}", "--data-binary", f"@{data}",
             f"{URL_FILE.read_text().strip()}/s/{name}/{action}"],
            capture_output=True,
            text=True,
        )
    try:
        reply = json.loads(result.stdout)
    except ValueError:
        sys.exit(f"{action} failed: {(result.stdout + result.stderr)[:2000]}")
    if "error" in reply:
        sys.exit(f"{action} failed: {reply['error']}")
    return reply


def run_script(name: str, script: str, env: dict | None = None, snapshot: str | None = None) -> int:
    started = time.time()
    body = {"argv": ["bash", "-c", script], "env": {"HOME": "/root", "USER": "root", **(env or {})}}
    if snapshot:
        body["snapshot"] = snapshot
    reply = post(name, "run", body)
    print(reply["output"], end="")
    print(f"[exit code {reply['exitCode']}, {time.time() - started:.0f} s]")
    return reply["exitCode"]


def script_of(path: pathlib.Path, arguments: list[str]) -> str:
    """A bash command that runs a local script with arguments in the container."""
    quoted = " ".join("'" + argument.replace("'", "'\\''") + "'" for argument in arguments)
    return f"bash -s -- {quoted} <<'HOME_SCRIPT_EOF'\n{path.read_text()}\nHOME_SCRIPT_EOF\n"


def build(name: str, arguments: list[str]) -> None:
    code = run_script(name, script_of(REPO / "bootstrap.sh", ["--warm", *arguments]))
    code = code or run_script(name, script_of(REPO / "sandboxes/verify.sh", []))
    if code:
        sys.exit(code)
    snapshot = post(name, "snapshot", {})
    print(f"snapshot {snapshot['id']} ({snapshot['size'] / 2**30:.1f} GiB)")
    post(name, "destroy", {})


def run(name: str, arguments: list[str]) -> None:
    snapshot = arguments[arguments.index("--snapshot") + 1] if "--snapshot" in arguments else None
    env, verify_arguments = {}, []
    if "--agents" in arguments:
        verify_arguments = ["--agents"]
        env["DOPPLER_TOKEN"] = subprocess.run(
            ["doppler", "configure", "get", "token", "--plain"], check=True, capture_output=True, text=True
        ).stdout.strip()
    sys.exit(run_script(name, script_of(REPO / "sandboxes/verify.sh", verify_arguments), env, snapshot))


def main() -> None:
    arguments = sys.argv[1:]
    action = arguments[0] if arguments else ""
    if action == "deploy":
        deploy()
    elif action == "teardown":
        print(wrangler("delete", "--force"), end="")
    elif action in ("build", "run", "destroy") and len(arguments) > 1:
        name = arguments[1]
        if action == "build":
            build(name, arguments[2:])
        elif action == "run":
            run(name, arguments[2:])
        else:
            print(post(name, "destroy", {}))
    else:
        sys.exit(__doc__)


if __name__ == "__main__":
    main()
