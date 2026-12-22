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
            # Build output of a checkout: the package builds its own.
            filter =
              path: _:
              !(
                pkgs.lib.hasInfix "/.runtime" path
                || pkgs.lib.hasInfix "__pycache__" path
                || baseNameOf path == "result"
              );
            name = "source";
          };
          lattice = pkgs.callPackage ./nix/package.nix { inherit src; };
          # The tools the make verbs call (qmlformat, qsb, node, python3).
          devTools = with pkgs; [
            gnumake
            nixfmt
            nodejs
            python3
            qt6.qtdeclarative
            qt6.qtshadertools
          ];
        in
        {
          inherit pkgs;
          packages = {
            default = lattice;
            inherit lattice;
          };
          checks = {
            inherit lattice;
            # The home-manager options: types from data/settings.json, and the files they write.
            module = import ./nix/test.nix { inherit pkgs self; };
            # The merge check, in the sandbox: format, parse lint, unit tests.
            make-check = pkgs.runCommand "lattice-make-check" {
              nativeBuildInputs = devTools;
              IN_NIX_SHELL = "pure";
            } "cp -r ${src} src && chmod -R u+w src && cd src && make check && touch $out";
          };
          devShell = pkgs.mkShell {
            packages = devTools ++ [ pkgs.quickshell ];
            inputsFrom = [ lattice ];
          };
        };

      all = forAll perSystem;
    in
    {
      packages = forAll (s: all.${s}.packages);
      checks = forAll (s: all.${s}.checks);
      devShells = forAll (s: {
        default = all.${s}.devShell;
      });
      homeManagerModules.default = import ./nix/hm-module.nix self;
      formatter = forAll (s: all.${s}.pkgs.nixfmt);
    };
}
