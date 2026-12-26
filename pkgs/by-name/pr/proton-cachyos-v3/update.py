#!/usr/bin/env python3
"""Update proton-cachyos-v3 to the latest stable CachyOS/proton-cachyos SLR release."""

from __future__ import annotations

import base64
import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path


RELEASES_URL = "https://api.github.com/repos/CachyOS/proton-cachyos/releases?per_page=30"


def github_get_bytes(url: str) -> bytes:
    headers = {"User-Agent": "nixTXgs"}
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read()


def current_version(repo_root: Path) -> str:
    res = subprocess.run(
        ["nix", "eval", "--raw", ".#packages.x86_64-linux.proton-cachyos-v3.version"],
        cwd=repo_root,
        text=True,
        capture_output=True,
    )
    return res.stdout.strip() if res.returncode == 0 else ""


def main() -> int:
    pkg_dir = Path(__file__).resolve().parent
    pkg_file = pkg_dir / "package.nix"
    repo_root = Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"],
            cwd=pkg_dir,
            text=True,
        ).strip()
    )

    try:
        releases = json.loads(github_get_bytes(RELEASES_URL))
    except Exception as exc:
        print(f"Warning: failed to query CachyOS/proton-cachyos releases: {exc}", file=sys.stderr)
        return 1

    target_version: str | None = None
    tarball_url: str | None = None
    sha512_url: str | None = None

    for rel in releases:
        if rel.get("draft") or rel.get("prerelease"):
            continue
        match = re.fullmatch(r"cachyos-(.+)-slr", rel.get("tag_name") or "")
        if not match:
            continue
        version = match.group(1)
        expected_tar = f"proton-cachyos-{version}-slr-x86_64_v3.tar.xz"
        expected_sum = f"proton-cachyos-{version}-slr-x86_64_v3.sha512sum"
        assets = {a.get("name"): a.get("browser_download_url") for a in rel.get("assets", [])}
        if expected_tar in assets:
            target_version = version
            tarball_url = assets[expected_tar]
            sha512_url = assets.get(expected_sum)
            break

    if not target_version or not tarball_url:
        print("Warning: no stable cachyos-*-slr x86_64_v3 release found.", file=sys.stderr)
        return 1

    if target_version == current_version(repo_root):
        return 0

    sri_hash: str | None = None
    if sha512_url:
        try:
            sum_text = github_get_bytes(sha512_url).decode("utf-8", errors="replace")
            hex_match = re.search(r"\b([0-9a-fA-F]{128})\b", sum_text)
            if hex_match:
                sri_hash = "sha512-" + base64.b64encode(bytes.fromhex(hex_match.group(1))).decode("ascii")
        except Exception as exc:
            print(f"Warning: failed to read upstream sha512sum ({exc}); falling back to nix prefetch.", file=sys.stderr)

    if not sri_hash:
        prefetch = subprocess.run(
            ["nix", "store", "prefetch-file", "--json", tarball_url],
            cwd=repo_root,
            text=True,
            capture_output=True,
        )
        if prefetch.returncode != 0:
            print(f"Warning: nix store prefetch-file failed: {prefetch.stderr.strip()}", file=sys.stderr)
            return 1
        sri_hash = json.loads(prefetch.stdout).get("hash")

    if not sri_hash:
        return 1

    content = pkg_file.read_text(encoding="utf-8")
    new_content, ver_subs = re.subn(
        r'(^\s*version\s*=\s*")[^"]+(";)',
        rf"\g<1>{target_version}\g<2>",
        content,
        count=1,
        flags=re.MULTILINE,
    )
    new_content, hash_subs = re.subn(
        r'(^\s*hash\s*=\s*")[^"]+(";)',
        rf"\g<1>{sri_hash}\g<2>",
        new_content,
        count=1,
        flags=re.MULTILINE,
    )
    if ver_subs != 1 or hash_subs != 1:
        print("Warning: failed to update version/hash fields in package.nix.", file=sys.stderr)
        return 1

    pkg_file.write_text(new_content, encoding="utf-8")
    return subprocess.run(
        ["nix", "build", "--no-link", ".#proton-cachyos-v3.steamcompattool"],
        cwd=repo_root,
        check=False,
    ).returncode


if __name__ == "__main__":
    raise SystemExit(main())
