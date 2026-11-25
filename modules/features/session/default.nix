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
        swaybg = daemon "${pkgs.swaybg}/bin/swaybg -i ${./terra-nova-everforest.jpg} -m fill";
        wlsunset = daemon "${pkgs.wlsunset}/bin/wlsunset -l 48.85 -L 2.35 -t 4800";
        polkit-gnome = daemon "${pkgs.polkit_gnome}/libexec/polkit-gnome-authentication-agent-1";
        wl-clip-persist = daemon "${pkgs.wl-clip-persist}/bin/wl-clip-persist --clipboard both";
        swayidle =
          daemon "${pkgs.swayidle}/bin/swayidle -w timeout 300 'swaylock -f' timeout 600 \"wlopm --off '*'\" resume \"wlopm --on '*'\" before-sleep 'swaylock -f'"
          // {
            path = [
              self'.packages.swaylock
              pkgs.wlopm
            ];
          };
      };

      # Kept here so River still has a portal once niri brings its own.
      xdg.portal = {
        enable = true;
        wlr = {
          enable = true;
          settings.screencast = {
            chooser_type = "dmenu";
            chooser_cmd = "${self'.packages.fuzzel}/bin/fuzzel --dmenu --prompt 'Share: '";
          };
        };
        config.river.default = [
          "wlr"
          "gtk"
        ];
      };
    }
  );
}
