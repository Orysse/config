{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.btop = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.btop ];
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.btop = inputs.wrappers.wrappers.btop.wrap {
        inherit pkgs;
        settings = {
          color_theme = "platine";
          # The terminal's bg0 shows through.
          theme_background = false;
          vim_keys = true;
        };
        # Rosé Pine port (rose-pine/btop) from the palette: gradients run grey to accent to love.
        themes.platine = with palette; ''
          theme[main_bg]="#${bg0}"
          theme[main_fg]="#${fg}"
          theme[title]="#${fg}"
          theme[hi_fg]="#${accent}"
          theme[selected_bg]="#${bg2}"
          theme[selected_fg]="#${fg}"
          theme[inactive_fg]="#${grey0}"
          theme[graph_text]="#${grey}"
          theme[meter_bg]="#${bg2}"
          theme[proc_misc]="#${grey}"
          theme[cpu_box]="#${bg3}"
          theme[mem_box]="#${bg3}"
          theme[net_box]="#${bg3}"
          theme[proc_box]="#${bg3}"
          theme[div_line]="#${bg3}"
          theme[temp_start]="#${aqua}"
          theme[temp_mid]="#${yellow}"
          theme[temp_end]="#${red}"
          theme[cpu_start]="#${aqua}"
          theme[cpu_mid]="#${purple}"
          theme[cpu_end]="#${red}"
          theme[free_start]="#${green}"
          theme[free_mid]="#${green}"
          theme[free_end]="#${aqua}"
          theme[cached_start]="#${purple}"
          theme[cached_mid]="#${purple}"
          theme[cached_end]="#${purple}"
          theme[available_start]="#${orange}"
          theme[available_mid]="#${orange}"
          theme[available_end]="#${yellow}"
          theme[used_start]="#${yellow}"
          theme[used_mid]="#${orange}"
          theme[used_end]="#${red}"
          theme[download_start]="#${aqua}"
          theme[download_mid]="#${aqua}"
          theme[download_end]="#${purple}"
          theme[upload_start]="#${orange}"
          theme[upload_mid]="#${orange}"
          theme[upload_end]="#${red}"
          theme[process_start]="#${aqua}"
          theme[process_mid]="#${purple}"
          theme[process_end]="#${red}"
        '';
      };
    };
}
