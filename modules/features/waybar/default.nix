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
        # custom/dnd runs makoctl; without it the module vanishes silently.
        path = with pkgs; [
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

      # One JSON line: tunnel names for the bar, addresses, peers and routed networks for the tooltip.
      # Routes come from every table: NetworkManager puts a full tunnel's default route in a policy table.
      vpnStatus = pkgs.writeShellApplication {
        name = "waybar-vpn";
        runtimeInputs = [
          pkgs.iproute2
          pkgs.jq
          pkgs.tailscale
          pkgs.networkmanager
        ];
        text = ''
          text=""
          tip=""
          nl=$'\n'
          sep="<span color='#${palette.grey}'>  │  </span>"
          wg_ico="${icon "purple" g.wireguard}"
          ts_ico="${icon "purple" g.tailscale}"
          ovpn_ico="${icon "purple" g.openvpn}"
          vpn_ico="${icon "purple" g.vpn}"
          # interface, name, icon, extra tooltip line; one call per tunnel.
          add() {
            local ifc=$1 name=$2 ico=$3 extra=$4 addr routes all=""
            addr=$(ip -j addr show dev "$ifc" | jq -r '[.[].addr_info[] | select(.family == "inet") | "\(.local)/\(.prefixlen)"] | join("  ")')
            # Tailscale's own 100.x peers and fd7a: addresses are noise, only subnets and default matter.
            routes=$(ip -j route show table all dev "$ifc" | jq -r '[.[] | select((.type // "unicast") == "unicast") | .dst | select(startswith("fe80") or startswith("100.") or startswith("fd7a:") | not)] | unique | map(if . == "default" then "all traffic" else . end) | join("\n  ")')
            if [[ $routes == *"all traffic"* ]]; then all=" all"; fi
            text+="''${text:+$sep}$ico $name$all"
            tip+="''${tip:+$nl$nl}$name  $addr$nl''${extra:+  $extra$nl}  ''${routes:-no route}"
          }
          for ifc in $(ip -j link show type wireguard | jq -r '.[].ifname'); do
            add "$ifc" "''${ifc#wg-}" "$wg_ico" ""
          done
          # Operator mode (see thinkpadConfiguration.nix): works unprivileged. Stopped or logged out = hidden.
          if ts=$(tailscale status --json 2>/dev/null) && [[ $(jq -r .BackendState <<<"$ts") == Running ]]; then
            add tailscale0 tailscale "$ts_ico" "$(jq -r '"\([.Peer[]? | select(.Online)] | length)/\(.Peer | length) peers online"' <<<"$ts")"
          fi
          # Other NetworkManager VPNs (OpenVPN plugin, OpenConnect...), by their tunnel device.
          while IFS=: read -r name type dev; do
            [[ $type == vpn && -n $dev ]] || continue
            svc=$(nmcli -g vpn.service-type connection show id "$name" 2>/dev/null || true)
            if [[ $svc == *.openvpn ]]; then i=$ovpn_ico; else i=$vpn_ico; fi
            add "$dev" "$name" "$i" ""
          done < <(nmcli -t -f NAME,TYPE,DEVICE connection show --active)
          # `check` is waybar's exec-if: show the module only when a tunnel is up.
          if [[ ''${1:-} == check ]]; then [[ -n $text ]]; exit; fi
          jq -nc --arg text "$text" --arg tip "$tip" '{text: $text, tooltip: $tip}'
        '';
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
            "custom/vpn"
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

          # Active WireGuard tunnels (wg- prefix dropped) and Tailscale; hidden when none is up. Hover for routes.
          "custom/vpn" = {
            exec = lib.getExe vpnStatus;
            return-type = "json";
            exec-if = "${lib.getExe vpnStatus} check";
            interval = 5;
            format = "{}";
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
