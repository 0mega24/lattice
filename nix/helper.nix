# latticectl: the command and the helpers of the shell. The tests run with the build.
{
  dbus,
  lib,
  rustPlatform,
}:
rustPlatform.buildRustPackage {
  pname = "latticectl";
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
  nativeCheckInputs = [ dbus ]; # helper/tests start a bus of their own
  meta = {
    description = "Command and helpers of the Lattice desktop shell";
    license = lib.licenses.mit;
    mainProgram = "latticectl";
  };
}
