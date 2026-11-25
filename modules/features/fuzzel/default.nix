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
          main.font = "IBM Plex Sans:size=12,Symbols Nerd Font:size=12";
          colors = {
            background = "${palette.bg0}ff";
            text = "${palette.fg}ff";
            match = "${palette.green}ff";
            selection = "${palette.bg2}ff";
            selection-text = "${palette.fg}ff";
            selection-match = "${palette.green}ff";
            border = "${palette.green}ff";
          };
        };
      };
    };
}
