# The shell in share/lattice, and bin/latticectl with the tools of data/tools.json and the Qt image and video plugins.
{
  lib,
  pkgs,
  stdenvNoCC,
  makeWrapper,
  helper,
  src,
}:
let
  # For scripts/wallmap (outline transition); kept off PATH. It downloads its model on first use.
  wallmapPython = pkgs.python3.withPackages (ps: [
    ps.rembg
    ps.onnxruntime
    ps.opencv4
    ps.numpy
    ps.pillow
    ps.scipy
  ]);
  tools = builtins.filter (t: t.nix != null) (
    builtins.fromJSON (builtins.readFile ../data/tools.json)
  );
  runtime = map (t: lib.getAttrFromPath (lib.splitString "." t.nix) pkgs) tools;
in
stdenvNoCC.mkDerivation {
  pname = "lattice";
  version = "0.1.0";
  inherit src;

  nativeBuildInputs = [ makeWrapper ];
  dontBuild = true; # the Makefile is for a checkout

  installPhase = ''
    runHook preInstall
    mkdir -p $out/share/lattice $out/bin
    cp -r . $out/share/lattice
    rm -r $out/share/lattice/helper
    # Here the program itself: it finds the shell by its own place.
    cp --remove-destination ${lib.getExe helper} $out/share/lattice/bin/latticectl
    makeWrapper $out/share/lattice/bin/latticectl $out/bin/latticectl \
      --set WALLMAP_PYTHON ${wallmapPython}/bin/python3 \
      --prefix PATH : ${lib.makeBinPath runtime} \
      --prefix QT_PLUGIN_PATH : ${
        lib.makeSearchPath pkgs.qt6.qtbase.qtPluginPrefix [
          pkgs.qt6.qtimageformats
          pkgs.qt6.qtmultimedia
        ]
      } \
      --prefix QML2_IMPORT_PATH : ${pkgs.qt6.qtmultimedia}/${pkgs.qt6.qtbase.qtQmlPrefix}
    runHook postInstall
  '';

  meta = {
    description = "Quickshell desktop shell for the Shale compositor";
    license = lib.licenses.mit; # what is from others has its notice in capture/LICENSE, fonts/ and licenses/
    platforms = lib.platforms.linux;
    mainProgram = "latticectl";
  };
}
