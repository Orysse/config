{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.waybar = moduleWithSystem (
    { self', ... }: { pkgs, ... }: {
      environment.systemPackages = [ self'.packages.waybar ];
      systemd.user.services.waybar = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        # custom/wireguard runs ip, awk and paste; without them it vanishes silently.
        path = with pkgs; [
          iproute2
          gawk
          coreutils
        ];
        serviceConfig = {
          ExecStart = "${self'.packages.waybar}/bin/waybar";
          Restart = "on-failure";
        };
      };
    }
  );
  perSystem = { pkgs, lib, ... }: {
    packages.waybar = inputs.wrappers.wrappers.waybar.wrap {
      inherit pkgs;
      settings = {
        layer = "bottom";
        position = "bottom";
        height = 36;
        spacing = 0;

        modules-left = [
          "river/tags"
          "niri/workspaces"
        ];
        modules-right = [
          "mpris"
          "network#speed"
          "network"
          "custom/wireguard"
          "cpu"
          "memory"
          "battery"
          "clock"
        ];

        "niri/workspaces".format = "{index} {name}";

        # waybar has no way to turn off mpris clicks: left click is play-pause.
        mpris = {
          format = "{artist} — {title}";
          max-length = 40;
          tooltip = false;
        };

        "river/tags" = {
          num-tags = 9;
          hide-vacant = true;
        };

        network = {
          format-wifi = "  {essid}";
          format-ethernet = "󰈀  {ipaddr}";
          format-disconnected = "offline";
          tooltip = false;
        };

        "network#speed" = {
          interval = 2;
          format = " {bandwidthDownBytes}  {bandwidthUpBytes}";
          format-disconnected = "";
          tooltip = false;
        };

        "custom/wireguard" = {
          exec = "ip -o link show type wireguard 2>/dev/null | awk -F': ' '{print $2}' | paste -sd' '";
          interval = 5;
          format = "  {}";
          exec-if = "ip -o link show type wireguard 2>/dev/null | grep -q wg";
          tooltip = false;
        };

        cpu = {
          format = "  {usage}%";
          tooltip = false;
        };
        memory = {
          format = "  {used:0.1f}G";
          tooltip = false;
        };

        battery = {
          format = "  {capacity}%";
          format-charging = " {capacity}%";
          states = {
            warning = 30;
            critical = 15;
          };
          tooltip = false;
        };

        clock = {
          format = "{:%H:%M   %a %d %b}";
          tooltip = false;
        };
      };
      # Colors come from the palette as @define-color, ahead of the stylesheet.
      "style.css".path = pkgs.writeText "waybar-style.css" (
        lib.concatMapAttrsStringSep "\n" (n: c: "@define-color ${n} #${c};") (removeAttrs palette [ "ansi" ])
        + "\n"
        + builtins.readFile ./style.css
      );
    };
  };
}
