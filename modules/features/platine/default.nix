{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.platine = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.quickshell ];
      # The single shell: wallpaper now, fil, feuille and notifications in later generations.
      systemd.user.services.quickshell = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${self'.packages.quickshell}/bin/quickshell";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.quickshell = inputs.wrappers.wrappers.quickshell.wrap {
        inherit pkgs;
        configDir = ./_shell;
        # QML reads these as NixInfo.palette.<key>.
        info.palette = removeAttrs palette [ "ansi" ];
      };
    };
}
