{
  description = "Lattice: a Quickshell desktop shell for the Shale compositor";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAll = nixpkgs.lib.genAttrs systems;

      perSystem =
        system:
        let
          pkgs = import nixpkgs { inherit system; };
          src = pkgs.lib.cleanSourceWith {
            src = ./.;
            # Not in the package: the build output of a checkout and the pictures of the README.
            filter =
              path: _:
              !(
                pkgs.lib.hasInfix "/.runtime" path
                || pkgs.lib.hasInfix "__pycache__" path
                || pkgs.lib.hasInfix "/helper/target" path
                || pkgs.lib.hasInfix "/docs/images" path
                || baseNameOf path == "result"
              );
            name = "source";
          };
          helper = pkgs.callPackage ./nix/helper.nix { };
          lattice = pkgs.callPackage ./nix/package.nix { inherit src helper; };
          # The tools the make verbs call (qmlformat, qsb, node, python3, and qs for tests/shale.mjs).
          devTools = with pkgs; [
            gnumake
            nixfmt
            nodejs
            python3
            quickshell
            qt6.qtdeclarative
            qt6.qtshadertools
          ];
        in
        {
          inherit pkgs;
          packages = {
            default = lattice;
            inherit lattice helper;
          };
          checks = {
            inherit lattice;
            # The home-manager options: types from data/settings.json, and the files they write.
            module = import ./nix/test.nix { inherit pkgs self; };
            helper-lint = helper.overrideAttrs (old: {
              pname = "latticectl-lint";
              nativeBuildInputs = old.nativeBuildInputs ++ [
                pkgs.clippy
                pkgs.rustfmt
              ];
              buildPhase = ''
                cargo fmt --check
                cargo clippy --all-targets --offline -- -D warnings
              '';
              doCheck = false;
              installPhase = "touch $out";
            });
            # The merge check, in the sandbox: format, parse lint, unit tests.
            make-check = pkgs.runCommand "lattice-make-check" {
              nativeBuildInputs = devTools;
              IN_NIX_SHELL = "pure";
            } "cp -r ${src} src && chmod -R u+w src && cd src && make check HELPER=${helper} && touch $out";
          };
          devShells = {
            default = pkgs.mkShell { packages = devTools; };
            # To work on helper/.
            helper = pkgs.mkShell {
              packages = [
                pkgs.clippy
                pkgs.rustfmt
              ];
              inputsFrom = [ helper ];
            };
          };
        };

      all = forAll perSystem;
    in
    {
      packages = forAll (s: all.${s}.packages);
      checks = forAll (s: all.${s}.checks);
      devShells = forAll (s: all.${s}.devShells);
      homeManagerModules.default = import ./nix/hm-module.nix self;
      formatter = forAll (s: all.${s}.pkgs.nixfmt);
    };
}
