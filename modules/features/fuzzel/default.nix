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
            font = "IBM Plex Mono:size=12,IosevkaTerm Nerd Font:size=12";
            width = 48;
            lines = 10;
            horizontal-pad = 16;
            vertical-pad = 10;
            inner-pad = 6;
          };
          # Translucent bg1 (blurred by niri), items in grey2, matches bright, green only on the selection.
          colors = {
            background = "${palette.bg1}d9";
            text = "${palette.grey2}ff";
            prompt = "${palette.grey}ff";
            input = "${palette.fg}ff";
            match = "${palette.fg}ff";
            selection = "${palette.bg2}ff";
            selection-text = "${palette.fg}ff";
            selection-match = "${palette.green}ff";
            border = "${palette.bg3}ff";
          };
          border = {
            width = 1;
            radius = 0;
          };
        };
      };
    };
}
