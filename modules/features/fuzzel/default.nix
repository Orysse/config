{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.fuzzel = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.fuzzel ];
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.fuzzel = inputs.wrappers.wrappers.fuzzel.wrap {
        inherit pkgs;
        settings = {
          main = {
            font = "IBM Plex Sans:size=12,Symbols Nerd Font:size=12";
            # Album accent written by Platine; [main] comes after [colors], so it overrides them.
            include = "/run/user/1000/platine/fuzzel.ini";
          };
          colors = {
            background = "${palette.bg0}d6";
            text = "${palette.fg}ff";
            match = "${palette.accent}ff";
            selection = "${palette.bg2}ff";
            selection-text = "${palette.fg}ff";
            selection-match = "${palette.accent}ff";
            border = "${palette.accent}ff";
          };
        };
      };
    };
}
