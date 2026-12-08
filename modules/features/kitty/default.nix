{
  inputs,
  moduleWithSystem,
  ...
}:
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
        themeFile = "everforest_dark_medium";
        extraConfig =
          builtins.readFile ./kitty.conf
          + "shell ${lib.getExe self'.packages.fish}\n"
          # Last, so the album accent written by Platine wins (reloaded on SIGUSR1).
          + "include /run/user/1000/platine/kitty.conf\n";
      };
    };
}
