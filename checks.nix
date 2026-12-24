{ pkgs }:

let
  inherit (pkgs.lib) fileset;

  nixSrc = fileset.toSource {
    root = ./.;
    fileset = fileset.fileFilter (file: file.hasExt "nix") ./.;
  };

  pySrc = fileset.toSource {
    root = ./.;
    fileset = fileset.fileFilter (file: file.hasExt "py") ./.;
  };

  byNameSrc = fileset.toSource {
    root = ./.;
    fileset = ./pkgs/by-name;
  };
in
{
  format-check =
    pkgs.runCommand "format-check"
      {
        nativeBuildInputs = [ pkgs.nixfmt ];
        src = nixSrc;
      }
      ''
        find "$src" -type f -name '*.nix' -exec nixfmt --check {} +
        touch "$out"
      '';

  statix =
    pkgs.runCommand "statix-check"
      {
        nativeBuildInputs = [ pkgs.statix ];
        src = nixSrc;
      }
      ''
        statix check "$src"
        touch "$out"
      '';

  deadnix =
    pkgs.runCommand "deadnix-check"
      {
        nativeBuildInputs = [ pkgs.deadnix ];
        src = nixSrc;
      }
      ''
        deadnix --fail "$src"
        touch "$out"
      '';

  python-check =
    pkgs.runCommand "python-check"
      {
        nativeBuildInputs = [ pkgs.python3 ];
        src = pySrc;
      }
      ''
        export PYTHONPYCACHEPREFIX="$TMPDIR/pycache"
        while IFS= read -r -d "" file; do
          python3 -m py_compile "$file"
        done < <(find "$src" -type f -name '*.py' -print0)
        touch "$out"
      '';

  by-name-structure =
    pkgs.runCommand "by-name-structure"
      {
        src = byNameSrc;
      }
      ''
        for shard_dir in "$src"/pkgs/by-name/*; do
          [ -d "$shard_dir" ] || { echo "Expected directory: $shard_dir" >&2; exit 1; }
          shard=$(basename "$shard_dir")
          if [ "''${#shard}" -ne 2 ] || [ "$shard" != "''${shard,,}" ]; then
            echo "Invalid shard name '$shard' (must be 2 lowercase chars)" >&2
            exit 1
          fi
          for pkg_dir in "$shard_dir"/*; do
            [ -d "$pkg_dir" ] || { echo "Expected directory: $pkg_dir" >&2; exit 1; }
            pkg=$(basename "$pkg_dir")
            expected="''${pkg:0:2}"
            expected="''${expected,,}"
            if [ "$shard" != "$expected" ]; then
              echo "Package '$pkg' is in shard '$shard' (expected '$expected')" >&2
              exit 1
            fi
            if [ ! -f "$pkg_dir/package.nix" ]; then
              echo "Missing package.nix in $pkg_dir" >&2
              exit 1
            fi
          done
        done
        touch "$out"
      '';
}
