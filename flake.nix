{
  description = "Flake for hermetic paperless-ai builds and NixOS module integration";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];

      forAllSystems = f:
        nixpkgs.lib.genAttrs systems (system: f (import nixpkgs { inherit system; }));
    in
    {
      overlays.default = final: prev: {
        paperless-ai = final.callPackage ./nix/pkgs/paperless-ai.nix { };
      };

      packages = forAllSystems (pkgs: {
        paperless-ai = pkgs.callPackage ./nix/pkgs/paperless-ai.nix { };
        default = self.packages.${pkgs.stdenv.hostPlatform.system}.paperless-ai;
      });

      apps = forAllSystems (pkgs: {
        paperless-ai = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.paperless-ai}/bin/paperless-ai";
        };
        default = self.apps.${pkgs.stdenv.hostPlatform.system}.paperless-ai;
      });

      nixosModules = {
        paperless-ai = import ./nix/modules/paperless-ai.nix;
        default = self.nixosModules.paperless-ai;
      };

      checks = forAllSystems (pkgs: {
        package-build = self.packages.${pkgs.stdenv.hostPlatform.system}.paperless-ai;
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = with pkgs; [
            nodejs_22
            nodePackages.npm
            nodePackages.prettier
            nodePackages.eslint
            python3
            pkg-config
            sqlite
            jq
            nixfmt
            statix
            deadnix
          ];
        };
      });

      formatter = forAllSystems (pkgs: pkgs.nixfmt);
    };
}
