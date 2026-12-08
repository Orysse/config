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
          anchor = "top-right";
          margin = "8";
          width = 380;
          padding = "10,14";
          border-size = 1;
          border-radius = 0;
          font = "IBM Plex Mono 11";
          format = "<b>%s</b>\\n<span color='#${palette.grey2}'>%b</span>";
          # Translucent bg1, blurred by niri behind it.
          background-color = "#${palette.bg1}d9";
          text-color = "#${palette.fg}";
          border-color = "#${palette.bg3}";
          default-timeout = 5000;
          max-visible = 3;
          icons = 0;
          group-by = "app-name,summary";
          "grouped".format = "<b>%s</b> <span color='#${palette.grey}'>×%g</span>\\n<span color='#${palette.grey2}'>%b</span>";
          "mode=do-not-disturb".invisible = 1;
          "urgency=critical" = {
            border-color = "#${palette.red}";
            default-timeout = 0;
          };
        };
      };
    };
}
