{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
  g = import ./_glyphs.nix;
  # Pango markup: a coloured icon followed by its value.
  icon = color: glyph: "<span color='#${palette.${color}}'>${glyph}</span>";
in
{
  flake.nixosModules.waybar = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      environment.systemPackages = [ self'.packages.waybar ];
      systemd.user.services.waybar = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        # custom/wireguard runs ip and awk, custom/dnd runs makoctl; without them they vanish silently.
        path = with pkgs; [
          iproute2
          gawk
          mako
        ];
        serviceConfig = {
          ExecStart = "${self'.packages.waybar}/bin/waybar";
          Restart = "on-failure";
        };
      };
    }
  );
  perSystem =
    { pkgs, lib, ... }:
    let
      # Slanted cuts between segments; their colours are set per id in style.css.
      cut = glyph: {
        format = glyph;
        tooltip = false;
      };
    in
    {
      packages.waybar = inputs.wrappers.wrappers.waybar.wrap {
        inherit pkgs;
        settings = {
          # top, not bottom: niri zooms background and bottom layers with the workspaces in the
          # overview; top stays put. Fullscreen windows still cover it.
          layer = "top";
          position = "bottom";
          height = 32;
          spacing = 0;

          # Two wings stepping from bg3 at the screen edges to bg0 in the middle (laptop-stock 3.3).
          # Left, music sits on bg0: a segment of its own would leave two touching cuts when it hides.
          modules-left = [
            "custom/nix"
            "custom/cut-l1"
            "niri/workspaces"
            "custom/cut-l2"
            "mpris"
          ];
          modules-right = [
            "custom/cut-r1"
            "custom/dnd"
            "custom/wireguard"
            "network"
            "custom/cut-r2"
            "wireplumber"
            "battery"
            "custom/cut-r3"
            "clock"
          ];

          "custom/nix" = {
            format = g.nix;
            tooltip = false;
          };
          "custom/cut-l1" = cut g.cutLeft;
          "custom/cut-l2" = cut g.cutLeft;
          "custom/cut-r1" = cut g.cutRight;
          "custom/cut-r2" = cut g.cutRight;
          "custom/cut-r3" = cut g.cutRight;

          "niri/workspaces".format = "{index}";

          # No on-click anywhere: the bar is read, never clicked.
          mpris = {
            format = "{status_icon} {artist}  <span color='#${palette.grey}'>{title}  {position}</span>";
            format-paused = "{status_icon} <span color='#${palette.grey}'>{artist}  {title}  paused</span>";
            status-icons = {
              playing = icon "green" g.music;
              paused = icon "grey" g.pause;
            };
            interval = 1;
            title-len = 40;
            on-click = "";
            on-click-middle = "";
            on-click-right = "";
            tooltip = false;
          };

          # Toggled by Mod+Shift+B, which signals waybar (RTMIN+8) to rerun this.
          "custom/dnd" = {
            exec = "makoctl mode | grep -qx do-not-disturb && echo dnd || true";
            interval = "once";
            signal = 8;
            format = "${icon "orange" g.dnd} <span color='#${palette.orange}'>{}</span>";
            tooltip = false;
          };

          # Active WireGuard interfaces, wg- prefix dropped; hidden when none is up.
          "custom/wireguard" = {
            exec = "ip -o link show type wireguard 2>/dev/null | awk -F': ' '{sub(/^wg-/, \"\", $2); printf \"%s%s\", s, $2; s=\" \"} END {print \"\"}'";
            exec-if = "ip -o link show type wireguard 2>/dev/null | grep -q .";
            interval = 5;
            format = "${icon "purple" g.vpn} {}";
            tooltip = false;
          };

          network = {
            format-wifi = "${icon "aqua" g.wifi} {essid}";
            format-ethernet = "${icon "aqua" g.wifi} {ifname}";
            format-disconnected = "${icon "red" g.wifiOff} <span color='#${palette.red}'>offline</span>";
            tooltip = false;
          };

          wireplumber = {
            format = "${icon "blue" g.volume} {volume}%";
            format-muted = "${icon "grey" g.mute} <span color='#${palette.grey}'>muted</span>";
            tooltip = false;
          };

          battery = {
            format = "{icon} {capacity}%";
            format-icons = map (icon "yellow") [
              g.bat10
              g.bat20
              g.bat30
              g.bat40
              g.bat50
              g.bat60
              g.bat70
              g.bat80
              g.bat90
              g.bat100
            ];
            format-charging = "${icon "green" g.batCharging} {capacity}%";
            format-critical = "${icon "red" g.batAlert} <span color='#${palette.red}'>{capacity}%</span>";
            states.critical = 10;
            tooltip = false;
          };

          clock = {
            format = "{0:%H:%M}  ${icon "green" g.calendar} {0:%a %d %b}";
            tooltip-format = "<tt>{calendar}</tt>";
          };
        };
        # Colors come from the palette as @define-color, ahead of the stylesheet.
        "style.css".path = pkgs.writeText "waybar-style.css" (
          lib.concatMapAttrsStringSep "\n" (n: c: "@define-color ${n} #${c};") (
            removeAttrs palette [ "ansi" ]
          )
          + "\n"
          + builtins.readFile ./style.css
        );
      };
    };
}
