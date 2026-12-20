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
  json = pkgs.formats.json { };
in
{
  options.programs.lattice = {
    enable = lib.mkEnableOption "Lattice, a Quickshell desktop shell for Shale";
    package = lib.mkOption {
      type = lib.types.package;
      default = self.packages.${pkgs.stdenv.hostPlatform.system}.lattice;
      defaultText = lib.literalExpression "lattice.packages.\${system}.lattice";
      description = "The lattice package.";
    };
    settings = lib.mkOption {
      type = json.type;
      default = { };
      example = {
        barStyle = "band";
        weatherLocation = "Berlin";
      };
      description = ''
        Defaults for the settings in docs/config.md, written to `$XDG_CONFIG_HOME/lattice/defaults.json`.
        What you change in the settings panel goes to `config.json` and wins over these.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
    xdg.configFile."lattice/defaults.json" = lib.mkIf (cfg.settings != { }) {
      source = json.generate "lattice-defaults.json" cfg.settings;
    };
  };
}
