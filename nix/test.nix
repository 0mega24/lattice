# Evaluates the home-manager module with stubs for home-manager's own options: what it writes, and
# what it refuses. `nix flake check` runs it.
{ pkgs, self }:
let
  inherit (pkgs) lib;
  eval =
    lattice:
    (lib.evalModules {
      specialArgs = { inherit pkgs; };
      modules = [
        self.homeManagerModules.default
        {
          options.home.packages = lib.mkOption { type = lib.types.listOf lib.types.package; };
          options.xdg.configFile = lib.mkOption {
            type = lib.types.attrsOf lib.types.anything;
            default = { };
          };
          config.programs.lattice = {
            enable = true;
          }
          // lattice;
        }
      ];
    }).config;
  # The files written, as attribute sets.
  files =
    lattice:
    lib.mapAttrs (_: f: builtins.fromJSON (builtins.unsafeDiscardStringContext f.text))
      (eval lattice).xdg.configFile;
  refused =
    settings: !(builtins.tryEval (builtins.deepSeq (files { inherit settings; }) true)).success;

  schema = builtins.fromJSON (builtins.readFile ../data/settings.json);
  settings = {
    mode = "light";
    panelOpacity = 0.7;
    lockTimeout = 600;
    launcherModes = [
      "run"
      "calc"
    ];
    bar.left = [ "mark" ];
    wallpaper = "~/walls/dawn.jpg";
  };
  cases = {
    "nothing set writes no file" = files { } == { };
    "settings are defaults the panel can change" =
      files { inherit settings; } == {
        "lattice/defaults.json" = settings;
      };
    "mutableSettings = false fixes them" =
      files {
        inherit settings;
        mutableSettings = false;
      } == {
        "lattice/fixed.json" = settings;
      };
    "a path literal goes to the store" =
      lib.hasPrefix builtins.storeDir
        (files { settings.wallpaper = ../data/settings.json; })."lattice/defaults.json".wallpaper;
    "every shell default is a valid option value" =
      files {
        settings = lib.listToAttrs (map (s: lib.nameValuePair s.key s.default) schema);
      }
      ? "lattice/defaults.json";
    "an unknown setting is refused" = refused { panelOpactiy = 0.7; };
    "a wrong type is refused" = refused { nightLight = "yes"; };
    "an unknown choice is refused" = refused { mode = "dim"; };
    "a number out of range is refused" = refused { radiusPanel = 40; };
    "an unknown list entry is refused" = refused { launcherModes = [ "runn" ]; };
    "a list below its minimum is refused" = refused { dashboardTabs = [ ]; };
  };
  failed = lib.attrNames (lib.filterAttrs (_: ok: !ok) cases);
in
if failed == [ ] then
  pkgs.runCommand "lattice-module-test" { }
    "echo '${toString (lib.length (lib.attrNames cases))} module cases ok' | tee $out"
else
  throw "lattice module: ${lib.concatStringsSep "; " failed}"
