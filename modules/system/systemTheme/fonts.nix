{ ... }:
{
  flake.nixosModules.fonts =
    { pkgs, ... }:
    {
      fonts.packages = with pkgs; [
        (ibm-plex.override {
          families = [
            "sans"
            "serif"
            "mono"
          ];
        })
        nerd-fonts.symbols-only
        nerd-fonts.iosevka-term
      ];
      fonts.fontconfig.defaultFonts = {
        monospace = [
          "IBM Plex Mono"
          "Symbols Nerd Font Mono"
        ];
        sansSerif = [
          "IBM Plex Sans"
          "Symbols Nerd Font"
        ];
        serif = [ "IBM Plex Serif" ];
      };
    };
}
