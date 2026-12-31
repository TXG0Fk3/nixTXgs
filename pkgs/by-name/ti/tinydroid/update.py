#!/usr/bin/env python3
"""Update tinydroid to the latest stable zhinea/tinydroid release."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_release_updater import update_github_release

if __name__ == "__main__":
    raise SystemExit(
        update_github_release(
            pkg_file=Path(__file__).with_name("package.nix"),
            attr="tinydroid",
            repo="zhinea/tinydroid",
            tag_pattern=r"v(.+)",
            asset_template="tinydroid-v{version}-linux-x86_64.tar.xz",
            checksum_template="SHA256SUMS",
            checksum_algo="sha256",
        )
    )
