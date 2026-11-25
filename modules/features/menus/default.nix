{ moduleWithSystem, ... }:
{
  flake.nixosModules.menus = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = with self'.packages; [
        menu-name-workspace
        menu-clipboard
        menu-albums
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

      # Albums come from the homelab (LAN or VPN only); Feishin plays them via its remote control.
      packages.menu-albums = pkgs.writeShellApplication {
        name = "menu-albums";
        runtimeInputs = [
          pkgs.curl
          pkgs.jq
          self'.packages.fuzzel
          pkgs.websocat
          pkgs.libnotify
          pkgs.coreutils
        ];
        text = ''
          albums_url=https://wall.int.abe.lc/wall/albums.json
          feishin_ws=ws://127.0.0.1:4333

          if ! albums=$(curl -fsS -m 5 "$albums_url"); then
            notify-send "wall.int injoignable"
            exit 1
          fi
          id=$(jq -r '.[] | "\(.artist) — \(.name)\(if .year then " · \(.year)" else "" end)\t\(.id)"' <<<"$albums" \
            | fuzzel --dmenu --with-nth=1 --accept-nth=2 --prompt 'album › ') || exit 0
          [ -n "$id" ] || exit 0
          # The id comes from remote JSON: let jq build the message.
          # Feishin drops a message whose socket closes right away: hold it open 1 s.
          if ! { jq -nc --arg id "$id" '{event: "play-album", id: $id}'; sleep 1; } | websocat -u "$feishin_ws"; then
            notify-send "Feishin n'écoute pas sur 4333"
            exit 1
          fi
        '';
      };
    };
}
