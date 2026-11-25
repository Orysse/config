# music-wall: the homelab's cover wall as a live, clickable wallpaper (started by river's init).
{
  perSystem =
    { pkgs, ... }:
    let
      python = pkgs.python3.withPackages (p: [
        p.pygobject3
        p.websocket-client
      ]);
    in
    {
      packages.music-wall = pkgs.stdenvNoCC.mkDerivation {
        pname = "music-wall";
        version = "0.1";
        dontUnpack = true;
        nativeBuildInputs = with pkgs; [
          wrapGAppsHook4
          gobject-introspection
        ];
        buildInputs = with pkgs; [
          gtk4
          gtk4-layer-shell
          webkitgtk_6_0
          glib-networking # TLS for WebKit and GIO
        ];
        installPhase = ''
          mkdir -p $out/bin
          { echo "#!${python}/bin/python3 -I"; cat ${./music-wall.py}; } > $out/bin/music-wall
          chmod +x $out/bin/music-wall
        '';
        # gtk4-layer-shell must load before libwayland-client; from Python only LD_PRELOAD does that.
        preFixup = ''
          gappsWrapperArgs+=(--set LD_PRELOAD ${pkgs.gtk4-layer-shell}/lib/libgtk4-layer-shell.so)
          # shortcut: the GL and Vulkan renderers drew only the window background here (2026-11-25, GTK 4.24); cairo is enough for 60 covers. Retry GPU on a GTK upgrade.
          gappsWrapperArgs+=(--set GSK_RENDERER cairo)
        '';
      };
    };
}
