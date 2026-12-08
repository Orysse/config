# Supersonic, the Navidrome client (laptop-stock 4): themed from the palette, IBM Plex Mono.
# Bit-perfect is set once in its settings (ReplayGain off, volume 100 %), persisted with ~/.config.
{ ... }:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.supersonic =
    { pkgs, ... }:
    let
      theme = pkgs.writeText "everforest.toml" (
        with palette;
        ''
          [SupersonicTheme]
          Name = "Everforest"
          Version = "0.2"
          SupportsDark = true
          SupportsLight = false

          [DarkColors]
          PageBackground = "#${bg0}"
          PageHeader = "#${bg0}"
          Background = "#${bg1}"
          HeaderBackground = "#${bg1}"
          ListHeader = "#${bg1}"
          MenuBackground = "#${bg1}"
          OverlayBackground = "#${bg1}"
          InputBackground = "#${bg1}"
          InputBorder = "#${bg3}"
          Button = "#${bg2}"
          DisabledButton = "#${bg1}"
          Hover = "#${bg2}"
          Pressed = "#${bg3}"
          Selection = "#${bg3}"
          ScrollBar = "#${bg3}"
          Separator = "#${bg2}"
          Shadow = "#00000066"
          Foreground = "#${fg}"
          Disabled = "#${grey0}"
          Placeholder = "#${grey0}"
          Primary = "#${green}"
          Focus = "#${green}"
          Hyperlink = "#${aqua}"
          ForegroundOnPrimary = "#${bg0}"
          ForegroundOnError = "#${bg0}"
          ForegroundOnSuccess = "#${bg0}"
          ForegroundOnWarning = "#${bg0}"
          Error = "#${red}"
          Success = "#${green}"
          Warning = "#${yellow}"
        ''
      );
    in
    {
      environment.systemPackages = [ pkgs.supersonic ];
      # Fyne's font, for Supersonic (the only Fyne app here).
      environment.sessionVariables.FYNE_FONT = "${pkgs.ibm-plex}/share/fonts/opentype/IBMPlexMono-Regular.otf";
      # Pick "Everforest" once in Supersonic's settings; the file itself follows the palette.
      systemd.user.tmpfiles.rules = [
        "d %h/.config/supersonic/themes 0755 - - -"
        "L+ %h/.config/supersonic/themes/everforest.toml - - - - ${theme}"
      ];
    };
}
