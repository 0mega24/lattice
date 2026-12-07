# home-manager module. Start the shell from the compositor (`latticectl start`); Shale has no
# systemd session to start it from. `latticectl setup` prints the autostart lines.
self:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.lattice;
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
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ cfg.package ];
  };
}
