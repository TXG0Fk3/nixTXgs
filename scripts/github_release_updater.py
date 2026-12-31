"""Reusable GitHub release updater for nixTXgs packages with custom asset/tag schemes."""

from __future__ import annotations

import base64
import json
import os
import re
import subprocess
import sys
import urllib.request
from pathlib import Path

_HEX_LENGTHS = {
    "sha256": 64,
    "sha512": 128,
}


def find_repo_root(start: Path) -> Path:
    return Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"],
            cwd=start,
            text=True,
        ).strip()
    )


def github_get_bytes(url: str) -> bytes:
    headers = {"User-Agent": "nixTXgs"}
    token = os.environ.get("GH_TOKEN") or os.environ.get("GITHUB_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    req = urllib.request.Request(url, headers=headers)
    with urllib.request.urlopen(req, timeout=30) as resp:
        return resp.read()


def current_version(attr: str, repo_root: Path) -> str:
    res = subprocess.run(
        ["nix", "eval", "--raw", f".#packages.x86_64-linux.{attr}.version"],
        cwd=repo_root,
        text=True,
        capture_output=True,
    )
    return res.stdout.strip() if res.returncode == 0 else ""


def digest_to_sri(digest: str | None) -> str | None:
    if not digest or ":" not in digest:
        return None
    algo, hex_value = digest.split(":", 1)
    hex_len = _HEX_LENGTHS.get(algo)
    if not hex_len or not re.fullmatch(rf"[0-9a-fA-F]{{{hex_len}}}", hex_value):
        return None
    encoded = base64.b64encode(bytes.fromhex(hex_value)).decode("ascii")
    return f"{algo}-{encoded}"


def resolve_sri_hash(
    tarball_url: str,
    checksum_url: str | None,
    checksum_algo: str,
    repo_root: Path,
    expected_asset: str | None = None,
    asset_digest: str | None = None,
) -> str | None:
    if checksum_url and checksum_algo in _HEX_LENGTHS:
        hex_len = _HEX_LENGTHS[checksum_algo]
        try:
            sum_text = github_get_bytes(checksum_url).decode("utf-8", errors="replace")
            hex_match = None
            if expected_asset:
                hex_match = re.search(
                    rf"([0-9a-fA-F]{{{hex_len}}})\s+\*?{re.escape(expected_asset)}(?:\s|$)",
                    sum_text,
                )
            if not hex_match:
                hex_match = re.search(rf"\b([0-9a-fA-F]{{{hex_len}}})\b", sum_text)
            if hex_match:
                digest = base64.b64encode(bytes.fromhex(hex_match.group(1))).decode("ascii")
                return f"{checksum_algo}-{digest}"
        except Exception as exc:
            print(
                f"Warning: failed to read upstream {checksum_algo}sum ({exc}); falling back to nix prefetch.",
                file=sys.stderr,
            )
    elif not checksum_url:
        sri = digest_to_sri(asset_digest)
        if sri:
            return sri

    prefetch = subprocess.run(
        ["nix", "store", "prefetch-file", "--json", tarball_url],
        cwd=repo_root,
        text=True,
        capture_output=True,
    )
    if prefetch.returncode != 0:
        print(f"Warning: nix store prefetch-file failed: {prefetch.stderr.strip()}", file=sys.stderr)
        return None
    return json.loads(prefetch.stdout).get("hash")


def update_github_release(
    *,
    pkg_file: Path,
    attr: str,
    repo: str,
    tag_pattern: str,
    asset_template: str,
    checksum_template: str | None = None,
    checksum_algo: str = "sha256",
    build_target: str | None = None,
    include_prerelease: bool = False,
) -> int:
    """Update a package.nix from the latest matching GitHub release and verify its build."""
    repo_root = find_repo_root(pkg_file.parent)
    releases_url = f"https://api.github.com/repos/{repo}/releases?per_page=30"

    try:
        releases = json.loads(github_get_bytes(releases_url))
    except Exception as exc:
        print(f"Warning: failed to query {repo} releases: {exc}", file=sys.stderr)
        return 1

    target_version: str | None = None
    expected_asset: str | None = None
    tarball_url: str | None = None
    checksum_url: str | None = None
    asset_digest: str | None = None

    for rel in releases:
        if rel.get("draft") or (not include_prerelease and rel.get("prerelease")):
            continue
        match = re.fullmatch(tag_pattern, rel.get("tag_name") or "")
        if not match:
            continue
        version = match.group(1)
        candidate_asset = asset_template.format(version=version)
        assets = {a.get("name"): a for a in rel.get("assets", [])}
        if candidate_asset in assets:
            asset_obj = assets[candidate_asset]
            target_version = version
            expected_asset = candidate_asset
            tarball_url = asset_obj.get("browser_download_url")
            asset_digest = asset_obj.get("digest")
            if checksum_template:
                checksum_obj = assets.get(checksum_template.format(version=version))
                checksum_url = checksum_obj.get("browser_download_url") if checksum_obj else None
            break

    if not target_version or not tarball_url:
        print(f"Warning: no matching release found for {attr} in {repo}.", file=sys.stderr)
        return 1

    if target_version == current_version(attr, repo_root):
        return 0

    sri_hash = resolve_sri_hash(
        tarball_url,
        checksum_url,
        checksum_algo,
        repo_root,
        expected_asset,
        asset_digest=asset_digest,
    )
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
        print(f"Warning: failed to update version/hash fields in {pkg_file}.", file=sys.stderr)
        return 1

    pkg_file.write_text(new_content, encoding="utf-8")
    return subprocess.run(
        ["nix", "build", "--no-link", build_target or f".#{attr}"],
        cwd=repo_root,
        check=False,
    ).returncode
