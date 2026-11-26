{ ... }:
{
  flake.nixosModules.cliphist =
    { pkgs, ... }:
    {
      # wl-copy and wl-paste in PATH: Claude Code pastes images through wl-paste.
      environment.systemPackages = [
        pkgs.cliphist
        pkgs.wl-clipboard
      ];
      systemd.user.services.cliphist = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        path = [ pkgs.cliphist ];
        # lib.getExe pkgs.wl-clipboard is wl-copy, not wl-paste.
        serviceConfig = {
          ExecStart = "${pkgs.wl-clipboard}/bin/wl-paste --watch cliphist -max-items 200 store";
          Restart = "on-failure";
        };
      };
    };
}
