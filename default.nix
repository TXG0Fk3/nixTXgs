{
  pkgs ? import <nixpkgs> { },
}:

let
  byNameDir = ./pkgs/by-name;
  dirNames =
    path:
    let
      entries = builtins.readDir path;
    in
    builtins.filter (name: entries.${name} == "directory") (builtins.attrNames entries);

  loadShard =
    shard:
    let
      shardPath = byNameDir + "/${shard}";
      pkgNames = builtins.filter (name: builtins.pathExists (shardPath + "/${name}/package.nix")) (
        dirNames shardPath
      );
    in
    map (name: {
      inherit name;
      value = pkgs.callPackage (shardPath + "/${name}/package.nix") { };
    }) pkgNames;
in
builtins.listToAttrs (builtins.concatMap loadShard (dirNames byNameDir))
