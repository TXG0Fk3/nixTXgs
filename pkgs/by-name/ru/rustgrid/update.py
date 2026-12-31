#!/usr/bin/env python3
"""Update rustgrid to the latest stable yisier/rustgrid GitHub release."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_release_updater import update_github_release

if __name__ == "__main__":
    raise SystemExit(
        update_github_release(
            pkg_file=Path(__file__).with_name("package.nix"),
            attr="rustgrid",
            repo="yisier/rustgrid",
            tag_pattern=r"v(\d+\.\d+\.\d+)",
            asset_template="RustGrid-{version}-linux-x64.tar.gz",
        )
    )
