# latticectl: the command and the helpers of the shell. The crates it depends on are a build of their own, made again
# only when Cargo.toml or Cargo.lock changes. `check` (format, clippy, tests) is next to the package, not a part of it.
{
  clippy,
  dbus,
  lib,
  runCommand,
  rustPlatform,
  rustfmt,
}:
let
  common = {
    version = "0.1.0";
    src = lib.fileset.toSource {
      root = ../helper;
      fileset = lib.fileset.unions [
        ../helper/src
        ../helper/tests
        ../helper/Cargo.toml
        ../helper/Cargo.lock
        ../helper/clippy.toml
        ../helper/rustfmt.toml
      ];
    };
    cargoLock.lockFile = ../helper/Cargo.lock;
    doCheck = false;
  };
  # The build folder after the same commands on an empty program. What cargo made of that program itself goes:
  # all files in the store are equally old, so cargo would take it for the real one.
  crates =
    args:
    rustPlatform.buildRustPackage (
      common
      // {
        pname = "latticectl-crates";
        src = runCommand "source" { } ''
          mkdir -p $out/src
          cp ${../helper/Cargo.toml} $out/Cargo.toml
          cp ${../helper/Cargo.lock} $out/Cargo.lock
          echo 'fn main() {}' > $out/src/main.rs
        '';
        installPhase = ''
          find target -depth -name '*latticectl*' -exec rm -r {} +
          mv target $out
        '';
        dontFixup = true;
      }
      // args
    );
  # One time for all files: cargo builds a crate again when a file of it is younger than what was made from it.
  with' = made: ''
    cp -r ${made} target
    chmod -R u+w target
    find target -exec touch -d "@$(date +%s.%N)" {} +
  '';

  debug = {
    nativeBuildInputs = [ clippy ];
    CARGO_PROFILE_DEV_DEBUG = "0";
  };
in
rustPlatform.buildRustPackage (
  common
  // {
    pname = "latticectl";
    preBuild = with' (crates { });
    passthru.check = rustPlatform.buildRustPackage (
      common
      // debug
      // {
        pname = "latticectl-check";
        nativeBuildInputs = debug.nativeBuildInputs ++ [
          dbus # helper/tests start a bus of their own
          rustfmt
        ];
        buildPhase = ''
          ${with' (
            crates (
              debug
              // {
                buildPhase = ''
                  cargo clippy --all-targets --offline
                  cargo test --no-run --offline
                '';
              }
            )
          )}
          cargo fmt --check
          cargo clippy --all-targets --offline -- -D warnings
          cargo test --offline
        '';
        installPhase = "touch $out";
      }
    );
    meta = {
      description = "Command and helpers of the Lattice desktop shell";
      license = lib.licenses.mit;
      mainProgram = "latticectl";
    };
  }
)
