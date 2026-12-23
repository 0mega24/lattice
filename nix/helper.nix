# latticectl: the command and the helpers of the shell. The unit tests run with the build.
{ lib, rustPlatform }:
rustPlatform.buildRustPackage {
  pname = "latticectl";
  version = "0.1.0";
  src = lib.fileset.toSource {
    root = ../helper;
    fileset = lib.fileset.unions [
      ../helper/src
      ../helper/Cargo.toml
      ../helper/Cargo.lock
      ../helper/clippy.toml
      ../helper/rustfmt.toml
    ];
  };
  cargoLock.lockFile = ../helper/Cargo.lock;
  meta = {
    description = "Command and helpers of the Lattice desktop shell";
    license = lib.licenses.mit;
    mainProgram = "latticectl";
  };
}
