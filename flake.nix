{
  description = "TXG0Fk3 personal Nix packages (nixTXgs)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = import nixpkgs {
            inherit system;
            config.allowUnfree = true;
          };
          all = import ./default.nix { inherit pkgs; };
        in
        nixpkgs.lib.filterAttrs (_: drv: nixpkgs.lib.meta.availableOn pkgs.stdenv.hostPlatform drv) all
      );

      overlays.default = import ./overlays/default.nix;

      homeManagerModules =
        let
          dir = ./modules/home-manager;
          entries = builtins.readDir dir;
          nixFiles = nixpkgs.lib.filterAttrs (
            name: type: type == "regular" && nixpkgs.lib.hasSuffix ".nix" name
          ) entries;
          named = nixpkgs.lib.mapAttrs' (
            name: _:
            nixpkgs.lib.nameValuePair (nixpkgs.lib.removeSuffix ".nix" name) (
              import (dir + "/${name}") { inherit self; }
            )
          ) nixFiles;
        in
        named
        // {
          default = {
            imports = builtins.attrValues named;
          };
        };

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt-tree);

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShellNoCC {
            packages = with pkgs; [
              nixfmt
              statix
              deadnix
              nix-update
              python3
            ];
          };
        }
      );

      checks = forAllSystems (system: import ./checks.nix { pkgs = nixpkgs.legacyPackages.${system}; });
    };
}
