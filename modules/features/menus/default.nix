{ moduleWithSystem, ... }:
{
  flake.nixosModules.menus = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = with self'.packages; [
        menu-name-workspace
        menu-clipboard
        menu-session
        menu-windows
        menu-audio
        menu-wifi
        menu-vpn
        menu-notifications
        focus-or-spawn
        menu-music
        window-up
      ];
    }
  );
  perSystem =
    { pkgs, self', ... }:
    let
      runtimeInputs = [
        self'.packages.fuzzel
        pkgs.niri
        pkgs.cliphist
        pkgs.wl-clipboard
      ];
    in
    {
      packages.menu-name-workspace = pkgs.writeShellApplication {
        name = "menu-name-workspace";
        inherit runtimeInputs;
        text = ''
          name=$(fuzzel --dmenu --prompt-only "nom de l'espace › ") || exit 0
          if [[ $name =~ [^[:space:]] ]]; then
            niri msg action set-workspace-name "$name"
          else
            niri msg action unset-workspace-name
          fi
        '';
      };

      # Pick first, so Escape never pipes an empty selection into wl-copy.
      packages.menu-clipboard = pkgs.writeShellApplication {
        name = "menu-clipboard";
        inherit runtimeInputs;
        text = ''
          sel=$(cliphist list | fuzzel --dmenu --prompt 'presse-papiers › ') || exit 0
          cliphist decode <<<"$sel" | wl-copy
        '';
      };

      packages.menu-session = pkgs.writeShellApplication {
        name = "menu-session";
        runtimeInputs = runtimeInputs ++ [ self'.packages.swaylock ];
        text = ''
          choice=$(printf '%s\n' lock suspend 'log out' reboot 'power off' \
            | fuzzel --dmenu --prompt 'session › ' --lines 5) || exit 0
          case $choice in
            lock) swaylock -f ;;
            suspend) systemctl suspend ;;
            'log out') niri msg action quit --skip-confirmation ;;
            reboot) systemctl reboot ;;
            'power off') systemctl poweroff ;;
          esac
        '';
      };
      # The id travels in the line, hidden by --with-nth: titles are never matched back.
      packages.menu-windows = pkgs.writeShellApplication {
        name = "menu-windows";
        runtimeInputs = runtimeInputs ++ [ pkgs.jq ];
        text = ''
          id=$(niri msg --json windows \
            | jq -r '.[] | "\(.id)\t\(.app_id // "")  \(.title // "" | gsub("[\t\n]"; " "))"' \
            | fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'fenêtre › ') || exit 0
          [[ $id =~ ^[0-9]+$ ]] || exit 0
          niri msg action focus-window --id "$id"
        '';
      };

      packages.menu-audio = pkgs.writeShellApplication {
        name = "menu-audio";
        runtimeInputs = runtimeInputs ++ [
          pkgs.jq
          pkgs.pipewire
          pkgs.wireplumber
        ];
        text = ''
          sinks=$(pw-dump | jq -r '.[] | select(.info.props."media.class"? == "Audio/Sink")
            | "\(.id)\t\(.info.props."node.description" // .info.props."node.name" | gsub("[\t\n]"; " "))"')
          id=$( { printf '%s\n' "$sinks"; printf 'mute\tmute / unmute\n'; } \
            | fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'sortie › ') || exit 0
          if [[ $id == mute ]]; then
            wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
          elif [[ $id =~ ^[0-9]+$ ]]; then
            wpctl set-default "$id"
          fi
        '';
      };

      # Known and open networks connect directly; a new secured one opens nmtui for its password.
      packages.menu-wifi = pkgs.writeShellApplication {
        name = "menu-wifi";
        runtimeInputs = runtimeInputs ++ [
          pkgs.networkmanager
          pkgs.gawk
        ];
        text = ''
          # -t escapes ':' in SSIDs as '\:'; split on the first unescaped one only.
          list=$(nmcli -t -f SIGNAL,SECURITY,SSID dev wifi list --rescan auto \
            | awk -F'\t' '{ s=$0; sig=s; sub(/:.*/, "", sig); s=substr(s, length(sig)+2)
                            sec=s; sub(/:.*/, "", sec); ssid=substr(s, length(sec)+2); gsub(/\\:/, ":", ssid)
                            if (ssid != "" && !seen[ssid]++) printf "%s\t%s  %s%%  %s\n", ssid, ssid, sig, sec }')
          ssid=$( { printf '%s\n' "$list"; printf '%s\t%s\n' '<off>' 'turn wifi off'; } \
            | fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'wifi › ') || exit 0
          [[ -n $ssid ]] || exit 0
          if [[ $ssid == '<off>' ]]; then
            nmcli radio wifi off
          elif nmcli -t -f NAME connection show | grep -Fxq -- "$ssid"; then
            nmcli connection up id "$ssid"
          elif nmcli -t -f SSID,SECURITY dev wifi list | grep -Fxq -- "$ssid:"; then
            nmcli dev wifi connect "$ssid"
          else
            kitty --class floating-nmtui nmtui connect "$ssid"
          fi
        '';
      };

      # Copies the picked notification (summary and body, looked up by id) to the clipboard.
      packages.menu-notifications = pkgs.writeShellApplication {
        name = "menu-notifications";
        runtimeInputs = runtimeInputs ++ [
          pkgs.jq
          pkgs.mako
        ];
        text = ''
          history=$(makoctl history -j)
          id=$( { printf 'restore\trestore last\ndismiss\tdismiss all\n'
                  jq -r '.[] | "\(.id)\t\(.app_name // "")  \(.summary // "")  \(.body // "") " | gsub("\n"; " ")' <<<"$history"; } \
            | fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'notifications › ') || exit 0
          case $id in
            restore) makoctl restore ;;
            dismiss) makoctl dismiss --all ;;
            *)
              [[ $id =~ ^[0-9]+$ ]] || exit 0
              jq -r --argjson id "$id" '.[] | select(.id == $id) | "\(.summary)\n\(.body)"' <<<"$history" | wl-copy
              ;;
          esac
        '';
      };

      # Toggles a NetworkManager WireGuard profile or Tailscale; ● = up, ○ = down.
      packages.menu-vpn = pkgs.writeShellApplication {
        name = "menu-vpn";
        runtimeInputs = runtimeInputs ++ [
          pkgs.networkmanager
          pkgs.tailscale
          pkgs.jq
          pkgs.libnotify
        ];
        text = ''
          active=$(nmcli -t -f NAME connection show --active)
          ts_up=0
          [[ $(tailscale status --json 2>/dev/null | jq -r '.BackendState // empty') == Running ]] && ts_up=1
          list=$(
            if ((ts_up)); then printf 'ts\t● tailscale\n'; else printf 'ts\t○ tailscale\n'; fi
            nmcli -t -f NAME,TYPE connection show | while IFS=: read -r name type; do
              [[ $type == wireguard || $type == vpn ]] || continue
              if grep -Fxq -- "$name" <<<"$active"; then mark="●"; else mark="○"; fi
              printf 'nm:%s\t%s %s\n' "$name" "$mark" "''${name#wg-}"
            done
          )
          sel=$(fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'vpn › ' <<<"$list") || exit 0
          case $sel in
            ts) if ((ts_up)); then cmd=(tailscale down); else cmd=(tailscale up); fi ;;
            nm:*)
              name=''${sel#nm:}
              if grep -Fxq -- "$name" <<<"$active"; then
                cmd=(nmcli connection down id "$name")
              else
                cmd=(nmcli connection up id "$name")
              fi
              ;;
            *) exit 0 ;;
          esac
          if ! out=$("''${cmd[@]}" 2>&1); then notify-send "vpn" "$out"; fi
        '';
      };

      # focus-or-spawn APP CMD...: focus APP's first window, launch CMD if it has none, and go
      # back to the previous window if APP is already focused (a scratchpad without hiding).
      packages.focus-or-spawn = pkgs.writeShellApplication {
        name = "focus-or-spawn";
        runtimeInputs = [
          pkgs.niri
          pkgs.jq
        ];
        text = ''
          app=$1
          shift
          if [[ $(niri msg --json focused-window | jq -r '.app_id // empty') == "$app" ]]; then
            exec niri msg action focus-window-previous
          fi
          id=$(niri msg --json windows | jq -r --arg a "$app" '[.[] | select(.app_id == $a)][0].id // empty')
          if [[ -n $id ]]; then
            exec niri msg action focus-window --id "$id"
          fi
          exec "$@"
        '';
      };

      # Search an album in Supersonic, then play it (its CLI talks to the running instance).
      packages.menu-music = pkgs.writeShellApplication {
        name = "menu-music";
        runtimeInputs = runtimeInputs ++ [
          pkgs.jq
          pkgs.supersonic
          pkgs.libnotify
        ];
        text = ''
          query=$(fuzzel --dmenu --prompt-only 'recherche › ') || exit 0
          [[ $query =~ [^[:space:]] ]] || exit 0
          # Clean the names only: the tab before them separates the hidden id.
          albums=$(supersonic -search-album "$query" \
            | jq -r 'def clean: gsub("[\t\n]"; " ");
                .[] | "\(.ID)\t\(.ArtistNames | join(", ") | clean)  \(.Name | clean)\(if .Date.Year then "  \(.Date.Year)" else "" end)"')
          if [[ -z $albums ]]; then
            notify-send "Aucun album pour « $query »"
            exit 0
          fi
          id=$(fuzzel --dmenu --with-nth=2 --accept-nth=1 --prompt 'album › ' <<<"$albums") || exit 0
          [[ $id =~ ^[A-Za-z0-9_-]+$ ]] || exit 0
          supersonic -play-album-by-id "$id"
        '';
      };

      # window-up move|focus (Mod+Shift+K, Mod+K): niri's usual move-window-up-or-to-workspace-up or
      # focus-window-or-workspace-up, except from the first row of workspace 1, where a new workspace
      # opens above (the output's trailing empty one, moved to index 1 without leaving the current
      # one, so the view only moves once) and the window, or the focus, goes up into it. The empty
      # workspace is named while it moves: niri recreates an unnamed trailing one instead of moving it.
      packages.window-up = pkgs.writeShellApplication {
        name = "window-up";
        runtimeInputs = [
          pkgs.niri
          pkgs.jq
        ];
        text = ''
          mode=$1
          workspaces=$(niri msg --json workspaces)
          idx=$(jq '.[] | select(.is_focused) | .idx' <<<"$workspaces")
          row=$(niri msg --json focused-window | jq '.layout.pos_in_scrolling_layout[1] // empty')
          if [[ $idx == 1 && $row == 1 ]]; then
            last=$(jq '(.[] | select(.is_focused) | .output) as $o | [.[] | select(.output == $o)] | length' <<<"$workspaces")
            niri msg action set-workspace-name --workspace "$last" window-up-new
            niri msg action move-workspace-to-index --reference window-up-new 1
            case $mode in
              move) niri msg action move-window-to-workspace window-up-new ;;
              focus) niri msg action focus-workspace window-up-new ;;
            esac
            niri msg action unset-workspace-name window-up-new
          else
            case $mode in
              move) niri msg action move-window-up-or-to-workspace-up ;;
              focus) niri msg action focus-window-or-workspace-up ;;
            esac
          fi
        '';
      };

    };
}
