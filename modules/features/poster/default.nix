# The playing album as the wallpaper (laptop-stock 3.6): awww shows what poster.sh builds.
{ moduleWithSystem, ... }:
let
  palette = import ../../system/systemTheme/_palette.nix;
  session = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
  };
in
{
  flake.nixosModules.poster = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      systemd.user.services.awww-daemon = session // {
        serviceConfig = {
          ExecStart = "${pkgs.awww}/bin/awww-daemon";
          Restart = "on-failure";
        };
      };
      systemd.user.services.poster = session // {
        after = session.after ++ [ "awww-daemon.service" ];
        wants = [ "awww-daemon.service" ];
        serviceConfig = {
          ExecStart = "${self'.packages.poster}/bin/poster";
          Restart = "always";
          RestartSec = 5;
          NoNewPrivileges = true;
          MemoryMax = "512M";
        };
      };
    }
  );
  perSystem =
    { pkgs, self', ... }:
    let
      # Decoders limited to what covers use; no delegates, no indirect @file reads, bounded sizes.
      magickPolicy = pkgs.writeTextDir "policy.xml" ''
        <policymap>
          <policy domain="delegate" rights="none" pattern="*"/>
          <policy domain="coder" rights="none" pattern="*"/>
          <policy domain="coder" rights="read|write" pattern="{JPEG,PNG,WEBP,XC,TTF,OTF}"/>
          <policy domain="path" rights="none" pattern="@*"/>
          <policy domain="resource" name="width" value="16KP"/>
          <policy domain="resource" name="height" value="16KP"/>
          <policy domain="resource" name="area" value="128MP"/>
          <policy domain="resource" name="memory" value="256MiB"/>
          <policy domain="resource" name="time" value="60"/>
        </policymap>
      '';
      fonts = "${pkgs.ibm-plex}/share/fonts/opentype";
    in
    {
      packages.poster = pkgs.writeShellApplication {
        name = "poster";
        runtimeInputs = with pkgs; [
          playerctl
          imagemagick
          curl
          coreutils
          awww
        ];
        runtimeEnv = {
          MAGICK_CONFIGURE_PATH = "${magickPolicy}";
          NAVIDROME = "https://navidrome.abe.lc";
          FONT = "${fonts}/IBMPlexMono-Regular.otf";
          FONT_LIGHT = "${fonts}/IBMPlexMono-Light.otf";
          BG = palette.bg0;
          FG = palette.fg;
          GREY = palette.grey2;
        };
        text = builtins.readFile ./poster.sh;
      };
      # The origin and text guards of poster.sh, run at build time.
      checks.poster = pkgs.runCommand "poster-self-test" { } ''
        HOME=$TMPDIR ${self'.packages.poster}/bin/poster --self-test
        touch $out
      '';
    };
}
