{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.wob = moduleWithSystem (
    { self', ... }: { ... }: {
      environment.systemPackages = [
        self'.packages.wob
        self'.packages.wob-daemon
        self'.packages.osd-volume
        self'.packages.osd-brightness
      ];
      systemd.user.services.wob = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${self'.packages.wob-daemon}/bin/wob-daemon";
          Restart = "on-failure";
        };
      };
    }
  );

  perSystem =
    {
      pkgs,
      self',
      ...
    }:
    let
      config = pkgs.writeText "wob.ini" ''
        timeout = 1000
        max = 100
        # Thin and flat, above waybar (32 px); volume blue and brightness yellow, like their bar icons.
        width = 320
        height = 22
        border_offset = 0
        border_size = 1
        bar_padding = 4
        anchor = bottom
        margin = 48
        border_color = ${palette.bg3}ff
        background_color = ${palette.bg1}d9
        bar_color = ${palette.blue}ff

        [style.brightness]
        bar_color = ${palette.yellow}ff
      '';
    in
    {
      packages.wob = inputs.wrappers.lib.wrapPackage [
        { inherit pkgs; }
        {
          package = pkgs.wob;
          flags."-c" = config;
        }
      ];

      packages.osd-volume = pkgs.writeShellApplication {
        name = "osd-volume";
        runtimeInputs = [
          pkgs.wireplumber
          pkgs.gawk
        ];
        text = builtins.readFile ./osd-volume.sh;
      };

      packages.osd-brightness = pkgs.writeShellApplication {
        name = "osd-brightness";
        runtimeInputs = [ pkgs.brightnessctl ];
        text = builtins.readFile ./osd-brightness.sh;
      };

      packages.wob-daemon = pkgs.writeShellApplication {
        name = "wob-daemon";
        runtimeInputs = [
          pkgs.coreutils
          self'.packages.wob
        ];
        text = builtins.readFile ./wob-daemon.sh;
      };
    };
}
