#!/usr/bin/env python3
"""Update proton-cachyos-v3-llvm to the latest stable CachyOS/proton-cachyos SLR release."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_release_updater import update_github_release

if __name__ == "__main__":
    raise SystemExit(
        update_github_release(
            pkg_file=Path(__file__).with_name("package.nix"),
            attr="proton-cachyos-v3-llvm",
            repo="CachyOS/proton-cachyos",
            tag_pattern=r"cachyos-(.+)-slr",
            asset_template="proton-cachyos-{version}-slr-x86_64_v3-llvm.tar.xz",
            checksum_template="proton-cachyos-{version}-slr-x86_64_v3-llvm.sha512sum",
            checksum_algo="sha512",
            build_target=".#proton-cachyos-v3-llvm.steamcompattool",
        )
    )
