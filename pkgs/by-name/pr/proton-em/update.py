#!/usr/bin/env python3
"""Update proton-em to the latest stable Etaash-mathamsetty/Proton release."""

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[4] / "scripts"))
from github_release_updater import update_github_release

if __name__ == "__main__":
    raise SystemExit(
        update_github_release(
            pkg_file=Path(__file__).with_name("package.nix"),
            attr="proton-em",
            # Upstream owner Etaash-mathamsetty renamed to BananaWorks07; GitHub currently redirects requests.
            repo="Etaash-mathamsetty/Proton",
            tag_pattern=r"EM-(.+)",
            asset_template="proton-EM-{version}.tar.xz",
            checksum_template="proton-EM-{version}.sha256sum",
            checksum_algo="sha256",
            build_target=".#proton-em.steamcompattool",
        )
    )
