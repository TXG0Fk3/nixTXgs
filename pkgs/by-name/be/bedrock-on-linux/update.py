#!/usr/bin/env python3
"""Update bedrock-on-linux using nix-update restricted to launcher vX.Y.Z tags."""

import shutil
import subprocess
from pathlib import Path


def main() -> int:
    repo_root = Path(__file__).resolve().parents[4]
    args = [
        "--flake",
        "--build",
        "--version-regex",
        r"^v([0-9]+\.[0-9]+\.[0-9]+)$",
        "bedrock-on-linux",
    ]
    if shutil.which("nix-update"):
        cmd = ["nix-update", *args]
    else:
        cmd = ["nix", "run", "nixpkgs#nix-update", "--", *args]
    return subprocess.run(cmd, cwd=repo_root, check=False).returncode


if __name__ == "__main__":
    raise SystemExit(main())
