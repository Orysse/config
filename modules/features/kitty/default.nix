{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.kitty = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = with self'.packages; [
        kitty
      ];
    }
  );
  perSystem =
    { pkgs, lib, self', ... }:
    {
      packages.kitty = inputs.wrappers.wrappers.kitty.wrap {
        inherit pkgs;
        font = {
          name = "IBM Plex Mono";
          size = 16;
        };
        themeFile = "rose-pine";
        # pine (green) is 3.4:1 and the cursor 2.3:1 on base: leaf and the accent instead.
        extraConfig =
          builtins.readFile ./kitty.conf
          + "shell ${lib.getExe self'.packages.fish}\n"
          + "color2 #${palette.green}\ncolor10 #${palette.green}\ncursor #${palette.accent}\n"
          # Last, so the album accent written by Platine wins (reloaded on SIGUSR1).
          + "include /run/user/1000/platine/kitty.conf\n";
      };
    };
}
