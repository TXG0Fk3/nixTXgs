#!/usr/bin/env python3
"""Update flea to the latest stable thisisgm/flea GitHub release."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_release_updater import update_github_release

if __name__ == "__main__":
    raise SystemExit(
        update_github_release(
            pkg_file=Path(__file__).with_name("package.nix"),
            attr="flea",
            repo="thisisgm/flea",
            tag_pattern=r"v(\d+\.\d+\.\d+)",
            asset_template="flea-v{version}-linux-x86_64.tar.gz",
            checksum_template="flea-v{version}-linux-x86_64.tar.gz.sha256",
            checksum_algo="sha256",
        )
    )
