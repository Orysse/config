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
    };
}
