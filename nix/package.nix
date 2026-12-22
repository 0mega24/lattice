# The shell in share/lattice, and bin/latticectl with the tools of data/tools.json and the Qt image plugins.
{
  lib,
  pkgs,
  stdenv,
  makeWrapper,
  pkg-config,
  wayland,
  wayland-scanner,
  wayland-protocols,
  src,
}:
let
  # dbus and gi for scripts/sleep-lock; the other helpers use the standard library.
  python = pkgs.python3.withPackages (ps: [
    ps.dbus-python
    ps.pygobject3
  ]);
  # For scripts/wallmap (outline transition); kept off PATH. It downloads its model on first use.
  wallmapPython = pkgs.python3.withPackages (ps: [
    ps.rembg
    ps.onnxruntime
    ps.opencv4
    ps.numpy
    ps.pillow
  ]);
  tools = builtins.filter (t: t.nix != null) (
    builtins.fromJSON (builtins.readFile ../data/tools.json)
  );
  runtime = [ python ] ++ map (t: lib.getAttrFromPath (lib.splitString "." t.nix) pkgs) tools;
in
stdenv.mkDerivation {
  pname = "lattice";
  version = "0.1.0";
  inherit src;

  nativeBuildInputs = [
    makeWrapper
    pkg-config
    wayland-scanner
    wayland-protocols
  ];
  buildInputs = [
    wayland
    python
  ];

  # The helpers build on first use in a checkout; the store is read-only, so build them now.
  buildPhase = ''
    runHook preBuild
    patchShebangs scripts bin
    scripts/build-toplevel-list
    scripts/build-display-probe
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/lattice $out/bin
    cp -r . $out/share/lattice
    makeWrapper $out/share/lattice/bin/latticectl $out/bin/latticectl \
      --set WALLMAP_PYTHON ${wallmapPython}/bin/python3 \
      --prefix PATH : ${lib.makeBinPath runtime} \
      --prefix QT_PLUGIN_PATH : ${pkgs.qt6.qtimageformats}/${pkgs.qt6.qtbase.qtPluginPrefix}
    runHook postInstall
  '';

  meta = {
    description = "Quickshell desktop shell for the Shale compositor";
    license = lib.licenses.mit; # capture/ is MIT too, under its own notice (capture/LICENSE)
    platforms = lib.platforms.linux;
    mainProgram = "latticectl";
  };
}
