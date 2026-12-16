"""Refresh Home Manager's Codex pin before an online rebuild."""

import base64
import hashlib
import json
import re
import subprocess
import sys
from http.client import HTTPException
from pathlib import Path
from tempfile import TemporaryDirectory
from urllib.request import urlopen

LATEST = "https://api.github.com/repos/openai/codex/releases/latest"
RELEASES = "https://github.com/openai/codex/releases/download"
CHECKSUMS = "codex-package_SHA256SUMS"


def fetch(url):
    with urlopen(url, timeout=8) as response:
        return response.read()


def update(path, system):
    original = path.read_bytes()
    pin = json.loads(original)
    release = json.loads(fetch(LATEST))
    tag = release["tag_name"]
    match = re.fullmatch(r"rust-v([0-9]+\.[0-9]+\.[0-9]+)", tag)
    if not match or release["draft"] or release["prerelease"]:
        raise ValueError("expected a stable Codex release")

    version = match[1]
    current = pin["version"]
    if tuple(map(int, version.split("."))) <= tuple(map(int, current.split("."))):
        return

    assets = {
        asset["name"]: asset["digest"]
        for asset in release["assets"]
        if asset["state"] == "uploaded"
    }
    base = f"{RELEASES}/{tag}"
    checksums = fetch(f"{base}/{CHECKSUMS}")
    if assets.get(CHECKSUMS) != "sha256:" + hashlib.sha256(checksums).hexdigest():
        raise ValueError("invalid release checksum file")

    # Validate every platform before changing the shared pin.
    entries = [
        line.split() for line in checksums.decode("ascii").splitlines() if line.strip()
    ]
    for target in pin["targets"].values():
        name = f"codex-package-{target['target']}.tar.gz"
        digest = assets.get(name) or ""
        if not re.fullmatch(r"sha256:[0-9a-f]{64}", digest):
            raise ValueError(f"missing SHA-256 for {name}")
        sha = digest.removeprefix("sha256:")
        if [value for value, filename in entries if filename == name] != [sha]:
            raise ValueError(f"missing or inconsistent checksum for {name}")
        target["hash"] = "sha256-" + base64.b64encode(bytes.fromhex(sha)).decode()

    # Nix verifies the local archive and reuses it for pkgs.fetchurl.
    local = pin["targets"][system]
    url = f"{base}/codex-package-{local['target']}.tar.gz"
    print(f"rebuild: fetching Codex {version}", file=sys.stderr)
    subprocess.run(
        [
            "nix",
            "store",
            "prefetch-file",
            "--json",
            "--expected-hash",
            local["hash"],
            url,
        ],
        check=True,
        stdout=subprocess.DEVNULL,
    )

    pin["version"] = version
    # Replace the whole file atomically, leaving edits made during the download alone.
    with TemporaryDirectory(dir=path.parent) as tmp:
        candidate = Path(tmp) / path.name
        candidate.write_text(json.dumps(pin, indent=2) + "\n")
        if path.is_symlink() or path.read_bytes() != original:
            raise ValueError("release file changed during update")
        candidate.chmod(path.stat().st_mode)
        candidate.replace(path)
    print(f"rebuild: Codex {current} -> {version}", file=sys.stderr)


if __name__ == "__main__":
    try:
        update(Path(sys.argv[1]), sys.argv[2])
    except (
        OSError,
        HTTPException,
        ValueError,
        KeyError,
        TypeError,
        subprocess.CalledProcessError,
    ) as error:
        sys.exit(f"Codex update: {error}")
