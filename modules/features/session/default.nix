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
      systemd.user.services = {
        wlsunset = daemon "${pkgs.wlsunset}/bin/wlsunset -l 48.85 -L 2.35 -t 4800";
        polkit-gnome = daemon "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        wl-clip-persist = daemon "${pkgs.wl-clip-persist}/bin/wl-clip-persist --clipboard both";
        swayidle =
          let
            # Quickshell lock, swaylock if the shell is down. ipc call returns at once:
            # the sleep lets the lock surface map before suspend.
            lock = "quickshell ipc call lock lock || swaylock -f; sleep 1";
          in
          daemon "${pkgs.swayidle}/bin/swayidle -w timeout 300 '${lock}' timeout 600 \"wlopm --off '*'\" resume \"wlopm --on '*'\" before-sleep '${lock}'"
          // {
            path = [
              self'.packages.quickshell
              self'.packages.swaylock
              pkgs.wlopm
            ];
          };
      };
    }
  );
}
