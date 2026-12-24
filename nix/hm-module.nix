# home-manager module. Start the shell from the compositor (`latticectl start`); Shale has no
# systemd session to start it from. `latticectl setup` prints the autostart lines.
# The lock's PAM service is a system setting, which home-manager can not write. On NixOS, add
# `security.pam.services.lattice = {};` to the system config; without it the lock uses the `login`
# service (spec/decisions/0002-lock-pam-service.md).
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.lattice;
  inherit (lib) types;
  json = (pkgs.formats.json { }).type;
  toml = pkgs.formats.toml { };

  # One option per setting of data/settings.json, so a typo or a wrong value fails the build.
  schema = builtins.fromJSON (builtins.readFile ../data/settings.json);
  typeOf =
    s:
    if s.type == "bool" then
      types.bool
    else if s.type == "number" then
      if
        lib.all lib.isInt [
          s.default
          s.min
          s.max
          s.step
        ]
      then
        types.ints.between s.min s.max
      else
        types.numbers.between s.min s.max
    else if s.type == "choice" then
      types.enum (map lib.head s.choices)
    else if s.type == "path" then
      # A path literal is copied to the store; "~/x" is the home folder, which the shell expands.
      types.coercedTo types.path (p: "${p}") types.str
    else if s.type == "list" then
      (if s.min or 0 > 0 then types.nonEmptyListOf else types.listOf) (
        if s ? choices then
          let
            known = types.enum (map lib.head s.choices ++ lib.attrNames (s.was or { }));
          in
          if s.plugins or false then types.either known (types.strMatching "plugin:.+") else known
        else
          json
      )
    else if s.type == "object" then
      types.attrsOf json
    else
      types.str;
  options = lib.listToAttrs (
    map (
      s:
      lib.nameValuePair s.key (
        lib.mkOption {
          type = types.nullOr (typeOf s);
          default = null;
          defaultText = lib.literalMD "not set; the shell uses `${builtins.toJSON s.default}`";
          description = s.help;
        }
      )
    ) schema
  );
  set = lib.filterAttrs (_: v: v != null) cfg.settings;
in
{
  options.programs.lattice = {
    enable = lib.mkEnableOption "Lattice, a Quickshell desktop shell for Shale";
    package = lib.mkOption {
      type = types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.lattice;
      defaultText = lib.literalExpression "lattice.packages.\${system}.lattice";
      description = "The lattice package.";
    };
    settings = lib.mkOption {
      type = types.submodule { inherit options; };
      default = { };
      example = {
        barStyle = "band";
        weatherLocation = "Berlin";
      };
      description = "The settings of docs/config.md. A setting left out keeps the shell's default.";
    };
    mutableSettings = lib.mkOption {
      type = types.bool;
      default = true;
      description = ''
        Whether the settings panel may change what `settings` sets. When true, `settings` are
        defaults (`defaults.toml`) and a change in the panel wins over them. When false, they are
        final (`fixed.toml`): the panel shows them as fixed. Settings not set here can be changed
        in the panel either way.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
    xdg.configFile = lib.mkIf (set != { }) {
      "lattice/${if cfg.mutableSettings then "defaults" else "fixed"}.toml".source =
        toml.generate "lattice.toml" set;
    };
  };
}
