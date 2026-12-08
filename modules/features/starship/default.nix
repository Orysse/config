{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.starship = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.starship ];
    }
  );
  perSystem =
    { pkgs, lib, ... }:
    {
      packages.starship = inputs.wrappers.wrappers.starship.wrap {
        inherit pkgs;
        settings = {
          palette = "everforest";
          add_newline = false;
          line_break.disabled = true;
          scan_timeout = 10;

          character = {
            success_symbol = "[❯](accent)";
            error_symbol = "[❯](red)";
            vimcmd_symbol = "[❯](green)";
          };
          directory.style = "bold accent";
          nix_shell = {
            disabled = false;
            format = "[$symbol](bold accent) ";
            symbol = "󱄅 ";
          };

          palettes.everforest = lib.mapAttrs (_: c: "#${c}") (removeAttrs palette [ "ansi" ]) // {
            accent = "#${palette.accent}";
          };
        };
      };
    };
}
