{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.zathura = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.zathura ];
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      # Rosé Pine port (rose-pine/zathura) from the palette; Ctrl-R recolours the page to match.
      packages.zathura = inputs.wrappers.wrappers.zathura.wrap {
        inherit pkgs;
        settings = with palette; {
          font = "IBM Plex Sans 11";
          selection-clipboard = "clipboard";
          default-bg = "#${bg0}";
          default-fg = "#${fg}";
          statusbar-bg = "#${bg1}";
          statusbar-fg = "#${grey}";
          inputbar-bg = "#${bg0}";
          inputbar-fg = "#${fg}";
          notification-bg = "#${bg1}";
          notification-fg = "#${fg}";
          notification-error-bg = "#${bg1}";
          notification-error-fg = "#${red}";
          notification-warning-bg = "#${bg1}";
          notification-warning-fg = "#${yellow}";
          completion-bg = "#${bg1}";
          completion-fg = "#${grey}";
          completion-group-bg = "#${bg1}";
          completion-group-fg = "#${grey0}";
          completion-highlight-bg = "#${bg2}";
          completion-highlight-fg = "#${fg}";
          index-bg = "#${bg0}";
          index-fg = "#${fg}";
          index-active-bg = "#${bg2}";
          index-active-fg = "#${fg}";
          highlight-color = "rgba(196,167,231,0.35)";
          highlight-active-color = "rgba(235,188,186,0.45)";
          recolor-lightcolor = "#${bg0}";
          recolor-darkcolor = "#${fg}";
          recolor-keephue = true;
        };
      };
    };
}
