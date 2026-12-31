# nixTXgs Agent Guidelines

## Purpose and Scope
- `nixTXgs` is TXG0Fk3's personal standalone Nix package repository, structured like `nixpkgs` / NUR (`pkgs/by-name`) and consumed via `overlays.default` or `packages.<system>.<pkg>`.
- Only standalone, reusable packages belong here.
- Host-specific kernel or Mesa overrides (for example `linuxBetelgeuse` or `mesaRigel`) belong in `NixOS-Config`, never in `nixTXgs`.

## Package Layout
- Every package must live at `pkgs/by-name/<2-char-lowercase-prefix>/<pname>/package.nix`, where `<2-char-lowercase-prefix>` is the lowercase first two characters of `<pname>`.
- Packages are auto-discovered by `default.nix` and re-exported by `overlays/default.nix` and `flake.nix`. Do not manually wire individual packages in `flake.nix`.
- Packages needing custom update logic (when `nix-update` cannot handle upstream tags or release assets) may place an executable `update.py` next to `package.nix`, which `scripts/update.py` discovers and runs automatically.
- If a custom script (such as `update.py`) has logic that applies to multiple packages, evaluate making it generic and extracting a reusable helper under `scripts/` (for example `scripts/github_release_updater.py`) instead of duplicating code across packages.

## Package Standards
- Use `finalAttrs` with `mkDerivation` / `buildRustPackage` / `buildNpmPackage` so `version` and `src` stay compatible with `nix-update`.
- Use explicit Nix store paths (`${pkgs.foo}/bin/foo`) where runtime binaries are referenced.
- Provide accurate `meta` fields (`description`, `homepage`, `license` only when verified, `platforms`, and `mainProgram` when applicable).
- Keep derivations clean, minimal, and free of dead code or unused inputs.

## Module Standards
- Keep module options minimal to avoid bloating the option catalog or creating schema maintenance churn.
- Prefer a freeform `settings` option (`pkgs.formats.json`, `yaml`, `toml`, etc.) with verified examples over mirroring every upstream config key as a typed sub-option.
- Promote individual keys to typed options only when they drive dedicated module behavior (such as wrapper flags, environment variables, file paths, or systemd services) or provide clear ergonomic value.

## Security and Supply-Chain Vetting
- Prefer official upstream sources and official release artifacts only.
- Never silently introduce obscure, suspicious, or low-trust third-party wrapper repos, random scripts, or unofficial repackagings; flag trust and maintenance tradeoffs upfront before adding them.

## Code, Comments, and Formatting
- Write all code, comments, documentation, and commit messages in English.
- Add concise comments only to explain non-obvious *why* (workarounds, upstream quirks, invariants); never narrate what the code already says.

## Git and Verification
- Never run `git push`.
- Before committing, always run:
  - `nix fmt`
  - `nix flake check`
  - `nix build --no-link .#<pkg>` for every added or modified package
