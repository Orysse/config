{ moduleWithSystem, ... }:
{
  flake.nixosModules.session = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    let
      daemon = exec: {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = exec;
          Restart = "on-failure";
        };
      };
    in
    {
      # Power button: a short press opens the session menu (niri bind), a long one powers off.
      services.logind.settings.Login = {
        HandlePowerKey = "ignore";
        HandlePowerKeyLongPress = "poweroff";
      };
      # Battery state for waybar and earlyoom notifications.
      services.upower.enable = true;

      systemd.user.services = {
        wlsunset = daemon "${pkgs.wlsunset}/bin/wlsunset -l 48.85 -L 2.35 -t 4800";
        wl-clip-persist = daemon "${pkgs.wl-clip-persist}/bin/wl-clip-persist --clipboard both";
        polkit-gnome = daemon "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        swayidle =
          daemon "${pkgs.swayidle}/bin/swayidle -w timeout 300 'swaylock -f' timeout 600 \"wlopm --off '*'\" resume \"wlopm --on '*'\" before-sleep 'swaylock -f'"
          // {
            path = [
              self'.packages.swaylock
              pkgs.wlopm
            ];
          };
      };
    }
  );
}
