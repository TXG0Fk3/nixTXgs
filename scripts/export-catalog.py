#!/usr/bin/env python3
"""Export package and module option metadata from the nixTXgs flake to JSON."""

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path
from typing import Any


NIX_PKG_APPLY = """pkgs:
builtins.mapAttrs (
  name: drv:
  let
    meta = drv.meta or { };
    tryField =
      val: fallback:
      let
        res = builtins.tryEval val;
      in
      if res.success then res.value else fallback;
  in
  {
    pname = tryField (drv.pname or name) name;
    version = tryField (drv.version or "") "";
    description = tryField (meta.description or "") "";
    longDescription = tryField (meta.longDescription or null) null;
    homepage = tryField (meta.homepage or null) null;
    changelog = tryField (meta.changelog or null) null;
    license = tryField (meta.license or null) null;
    mainProgram = tryField (meta.mainProgram or null) null;
    broken = tryField (meta.broken or false) false;
    unfree = tryField (meta.unfree or false) false;
    insecure = tryField (meta.insecure or false) false;
  }
) pkgs"""


def run_cmd(cmd: list[str], cwd: Path, check: bool = True) -> subprocess.CompletedProcess[str]:
    return subprocess.run(cmd, cwd=cwd, text=True, capture_output=True, check=check)


def nix_eval_json(expr_or_ref: str, cwd: Path, apply_expr: str | None = None, check: bool = True) -> Any:
    cmd = ["nix", "eval", "--json"]
    if apply_expr is not None:
        cmd.extend(["--apply", apply_expr])
    cmd.append(expr_or_ref)
    res = run_cmd(cmd, cwd=cwd, check=False)
    if res.returncode != 0:
        if check:
            raise RuntimeError(f"nix eval failed for {expr_or_ref}: {res.stderr.strip()}")
        return None
    return json.loads(res.stdout)


def normalize_licenses(raw_license: Any) -> list[dict[str, Any]]:
    if raw_license is None:
        return []
    items = raw_license if isinstance(raw_license, list) else [raw_license]
    normalized: list[dict[str, Any]] = []
    for item in items:
        if isinstance(item, dict):
            normalized.append(
                {
                    "spdxId": item.get("spdxId") or None,
                    "shortName": item.get("shortName") or None,
                    "fullName": item.get("fullName") or item.get("shortName") or item.get("spdxId") or "Unknown",
                    "free": item.get("free"),
                    "url": item.get("url") or None,
                }
            )
        elif isinstance(item, str) and item.strip():
            normalized.append(
                {
                    "spdxId": None,
                    "shortName": item.strip(),
                    "fullName": item.strip(),
                    "free": None,
                    "url": None,
                }
            )
    return normalized


def read_nixpkgs_lock(repo_root: Path) -> dict[str, Any]:
    lock_path = repo_root / "flake.lock"
    if not lock_path.exists():
        return {"rev": None, "shortRev": None, "lastModified": None}
    lock_data = json.loads(lock_path.read_text(encoding="utf-8"))
    node = lock_data.get("nodes", {}).get("nixpkgs", {}).get("locked", {})
    rev = node.get("rev")
    last_modified = node.get("lastModified")
    last_modified_iso = (
        datetime.fromtimestamp(last_modified, tz=timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")
        if isinstance(last_modified, int)
        else None
    )
    return {
        "rev": rev,
        "shortRev": rev[:7] if isinstance(rev, str) and len(rev) >= 7 else rev,
        "lastModified": last_modified_iso,
    }


def export_packages(repo_root: Path, repo_url: str, branch: str) -> tuple[list[str], list[dict[str, Any]]]:
    systems = nix_eval_json(".#packages", cwd=repo_root, apply_expr="builtins.attrNames")
    if not isinstance(systems, list):
        raise RuntimeError("Expected list of systems from .#packages")
    systems = sorted(systems)

    merged: dict[str, dict[str, Any]] = {}
    for system in systems:
        pkg_map = nix_eval_json(f".#packages.{system}", cwd=repo_root, apply_expr=NIX_PKG_APPLY)
        if not isinstance(pkg_map, dict):
            continue
        for attr, info in pkg_map.items():
            licenses = normalize_licenses(info.get("license"))
            has_unfree_license = any(lic.get("free") is False for lic in licenses)
            unfree = bool(info.get("unfree")) or has_unfree_license

            shard = attr[:2].lower()
            rel_source = f"pkgs/by-name/{shard}/{attr}/package.nix"
            source_path = rel_source if (repo_root / rel_source).is_file() else None
            source_url = f"{repo_url}/blob/{branch}/{source_path}" if source_path else None

            if attr not in merged:
                merged[attr] = {
                    "attr": attr,
                    "pname": info.get("pname") or attr,
                    "version": info.get("version") or "",
                    "description": info.get("description") or "",
                    "longDescription": info.get("longDescription") or None,
                    "homepage": info.get("homepage") or None,
                    "changelog": info.get("changelog") or None,
                    "licenses": licenses,
                    "mainProgram": info.get("mainProgram") or None,
                    "systems": [system],
                    "broken": bool(info.get("broken")),
                    "unfree": unfree,
                    "insecure": bool(info.get("insecure")),
                    "sourcePath": source_path,
                    "sourceUrl": source_url,
                }
            else:
                existing = merged[attr]
                if system not in existing["systems"]:
                    existing["systems"].append(system)
                existing["broken"] = existing["broken"] or bool(info.get("broken"))
                existing["unfree"] = existing["unfree"] or unfree
                existing["insecure"] = existing["insecure"] or bool(info.get("insecure"))

    packages = sorted(merged.values(), key=lambda item: item["attr"])
    for pkg in packages:
        pkg["systems"] = sorted(pkg["systems"])
    return systems, packages


def normalize_declaration(decl: Any, repo_root: Path, repo_url: str, branch: str) -> dict[str, Any]:
    raw_path = str(decl.get("path", "") if isinstance(decl, dict) else decl)
    raw_url = decl.get("url") if isinstance(decl, dict) else None
    rel_path = raw_path
    root_str = str(repo_root)
    if raw_path.startswith(root_str + "/"):
        rel_path = raw_path[len(root_str) + 1 :]
    elif "/nix/store/" in raw_path:
        parts = raw_path.split("-source/", 1)
        if len(parts) == 2:
            rel_path = parts[1]

    url = raw_url or f"{repo_url}/blob/{branch}/{rel_path}"
    return {"path": rel_path, "url": url}


def export_options(repo_root: Path, repo_url: str, branch: str) -> list[dict[str, Any]]:
    """Probe nixosModules and homeManagerModules when present and extract option docs."""
    module_outputs = [
        ("nixos", "nixosModules"),
        ("home-manager", "homeManagerModules"),
    ]
    all_options: dict[tuple[str, str], dict[str, Any]] = {}

    for scope, flake_attr in module_outputs:
        module_names = nix_eval_json(
            f".#{flake_attr}",
            cwd=repo_root,
            apply_expr="builtins.attrNames",
            check=False,
        )
        if not isinstance(module_names, list) or not module_names:
            continue

        # Skip the aggregate "default" module when named modules exist so each option keeps its specific moduleName.
        if "default" in module_names and len(module_names) > 1:
            module_names = [m for m in module_names if m != "default"]

        for mod_name in sorted(module_names):
            if mod_name == "default" and len(module_names) > 1:
                continue
            eval_expr = f"""
let
  flake = builtins.getFlake (toString {json.dumps(str(repo_root))});
  pkgs = flake.inputs.nixpkgs.legacyPackages.x86_64-linux;
  lib = pkgs.lib;
  mod = flake.{flake_attr}.{mod_name};
  evaluated = lib.evalModules {{
    specialArgs = {{ inherit pkgs; }};
    modules = [
      {{ _module.check = false; }}
      mod
    ];
  }};
  docs = pkgs.nixosOptionsDoc {{
    options = builtins.removeAttrs evaluated.options [ "_module" ];
  }};
  rawJson = builtins.fromJSON (builtins.readFile "${{docs.optionsJSON}}/share/doc/nixos/options.json");
in
rawJson
"""
            res = run_cmd(
                ["nix", "eval", "--impure", "--json", "--expr", eval_expr],
                cwd=repo_root,
                check=False,
            )
            if res.returncode != 0:
                print(
                    f"Warning: skipping options for {flake_attr}.{mod_name}: {res.stderr.strip()}",
                    file=sys.stderr,
                )
                continue

            raw_options = json.loads(res.stdout)
            if not isinstance(raw_options, dict):
                continue

            for opt_name, opt in raw_options.items():
                if opt_name.startswith("_module."):
                    continue
                default_val = opt.get("default")
                example_val = opt.get("example")
                decls = [
                    normalize_declaration(d, repo_root, repo_url, branch)
                    for d in opt.get("declarations", [])
                ]
                all_options[(scope, opt_name)] = {
                    "name": opt_name,
                    "moduleType": scope,
                    "moduleName": mod_name,
                    "type": opt.get("type") or "unknown",
                    "default": default_val.get("text") if isinstance(default_val, dict) else default_val,
                    "example": example_val.get("text") if isinstance(example_val, dict) else example_val,
                    "description": opt.get("description") or "",
                    "declarations": decls,
                }

    return [all_options[key] for key in sorted(all_options.keys(), key=lambda k: (k[1], k[0]))]


def main() -> int:
    parser = argparse.ArgumentParser(description="Export nixTXgs catalog JSON from the flake.")
    parser.add_argument("--out", type=Path, help="Output file path (defaults to stdout).")
    parser.add_argument(
        "--repo-url",
        default="https://github.com/TXG0Fk3/nixTXgs",
        help="Canonical GitHub repository URL.",
    )
    parser.add_argument("--branch", default="master", help="Source branch for file links.")
    args = parser.parse_args()

    repo_root = Path(run_cmd(["git", "rev-parse", "--show-toplevel"], cwd=Path.cwd()).stdout.strip())
    commit_sha = run_cmd(["git", "rev-parse", "HEAD"], cwd=repo_root).stdout.strip()
    short_sha = run_cmd(["git", "rev-parse", "--short", "HEAD"], cwd=repo_root).stdout.strip()

    systems, packages = export_packages(repo_root, args.repo_url, args.branch)
    options = export_options(repo_root, args.repo_url, args.branch)

    catalog = {
        "schemaVersion": 1,
        "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "repo": {
            "name": "nixTXgs",
            "url": args.repo_url,
            "flakeRef": "github:TXG0Fk3/nixTXgs",
            "branch": args.branch,
            "commit": commit_sha,
            "shortCommit": short_sha,
        },
        "nixpkgs": read_nixpkgs_lock(repo_root),
        "systems": systems,
        "packages": packages,
        "options": options,
    }

    payload = json.dumps(catalog, indent=2, ensure_ascii=False) + "\n"
    if args.out is not None:
        args.out.parent.mkdir(parents=True, exist_ok=True)
        args.out.write_text(payload, encoding="utf-8")
    else:
        sys.stdout.write(payload)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
