{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.mako = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      # mako's D-Bus activation file points to mako.service, this unit.
      environment.systemPackages = [
        self'.packages.mako
        pkgs.libnotify
      ];
      systemd.user.services.mako = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "dbus";
          BusName = "org.freedesktop.Notifications";
          ExecStart = "${self'.packages.mako}/bin/mako";
          Restart = "on-failure";
        };
      };
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.mako = inputs.wrappers.wrappers.mako.wrap {
        inherit pkgs;
        settings = {
          anchor = "bottom-right";
          # Bottom margin = waybar height (36) + 8. wob, centered at the bottom, uses 88.
          margin = "0,8,44,0";
          font = "IBM Plex Sans 11";
          format = ''<span font_family="IBM Plex Serif"><b>%s</b></span>\n%b'';
          background-color = "#${palette.bg0}";
          text-color = "#${palette.fg}";
          border-color = "#${palette.bg2}";
          default-timeout = 5000;
          max-visible = 3;
          icons = 0;
          "mode=do-not-disturb".invisible = 1;
          "urgency=critical" = {
            border-color = "#${palette.red}";
            default-timeout = 0;
          };
        };
      };
    };
}
