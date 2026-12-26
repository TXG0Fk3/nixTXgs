#!/usr/bin/env python3
"""Update packages in nixTXgs using per-package update.py hooks or nix-update."""

import argparse
import os
import shutil
import subprocess
import sys
from pathlib import Path


def run(cmd: list[str], cwd: Path, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, check=check)


def eval_version(pkg: str, repo_root: Path) -> str:
    res = subprocess.run(
        ["nix", "eval", "--raw", f".#packages.x86_64-linux.{pkg}.version"],
        cwd=repo_root,
        text=True,
        capture_output=True,
    )
    return res.stdout.strip() if res.returncode == 0 else "unknown"


def run_nix_update(pkg: str, repo_root: Path) -> bool:
    if shutil.which("nix-update"):
        cmd = ["nix-update", "--flake", "--build", pkg]
    else:
        cmd = ["nix", "run", "nixpkgs#nix-update", "--", "--flake", "--build", pkg]
    return run(cmd, cwd=repo_root, check=False).returncode == 0


def run_package_update(pkg: str, pkg_dir: Path, repo_root: Path) -> bool:
    custom_updater = pkg_dir / "update.py"
    if custom_updater.is_file():
        return run([sys.executable, str(custom_updater)], cwd=repo_root, check=False).returncode == 0
    return run_nix_update(pkg, repo_root)


def main() -> int:
    parser = argparse.ArgumentParser(description="Update nixTXgs packages.")
    parser.add_argument(
        "--bump-nixpkgs",
        action="store_true",
        help="Also update flake.lock before updating packages.",
    )
    args = parser.parse_args()

    repo_root = Path(
        subprocess.check_output(
            ["git", "rev-parse", "--show-toplevel"],
            text=True,
        ).strip()
    )

    lock_bumped = False
    flake_lock = repo_root / "flake.lock"
    flake_lock_bak = repo_root / "flake.lock.bak"

    if args.bump_nixpkgs:
        print("==> Updating flake.lock...")
        shutil.copy2(flake_lock, flake_lock_bak)
        if (
            run(["nix", "flake", "update"], cwd=repo_root, check=False).returncode == 0
            and run(["nix", "flake", "check"], cwd=repo_root, check=False).returncode == 0
        ):
            lock_bumped = flake_lock.read_bytes() != flake_lock_bak.read_bytes()
            flake_lock_bak.unlink(missing_ok=True)
        else:
            print(
                "Warning: flake.lock update failed checks; restoring previous flake.lock.",
                file=sys.stderr,
            )
            shutil.move(str(flake_lock_bak), str(flake_lock))

    updated: list[str] = []
    failed: list[str] = []

    pkg_files = sorted((repo_root / "pkgs" / "by-name").glob("*/*/package.nix"))
    for pkg_file in pkg_files:
        pkg_dir = pkg_file.parent
        pkg = pkg_dir.name
        rel_dir = str(pkg_dir.relative_to(repo_root))

        before_ver = eval_version(pkg, repo_root)
        print(f"==> Checking {pkg} (current: {before_ver})...")

        if run_package_update(pkg, pkg_dir, repo_root):
            diff_res = run(["git", "diff", "--quiet", "--", rel_dir], cwd=repo_root, check=False)
            if diff_res.returncode != 0:
                after_ver = eval_version(pkg, repo_root)
                updated.append(f"{pkg}: {before_ver} -> {after_ver}")
        else:
            print(
                f"Warning: failed to update/build {pkg}; reverting changes.",
                file=sys.stderr,
            )
            run(["git", "checkout", "--", rel_dir], cwd=repo_root, check=False)
            failed.append(pkg)

    run(["nix", "fmt"], cwd=repo_root)
    run(["nix", "flake", "check"], cwd=repo_root)

    summary_parts: list[str] = []
    if lock_bumped:
        summary_parts.append("nixpkgs")
    summary_parts.extend(updated)

    print("==> Summary:")
    print(f"Updated: {len(updated)}")
    print(f"Failed: {len(failed)}")

    github_output = os.environ.get("GITHUB_OUTPUT")
    if github_output:
        with open(github_output, "a", encoding="utf-8") as fh:
            if summary_parts:
                fh.write("updated=true\n")
                fh.write(f"message={'; '.join(summary_parts)}\n")
            else:
                fh.write("updated=false\n")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
