{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
  session = {
    wantedBy = [ "graphical-session.target" ];
    partOf = [ "graphical-session.target" ];
    after = [ "graphical-session.target" ];
  };
in
{
  flake.nixosModules.platine = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      environment.systemPackages = [
        self'.packages.quickshell
        self'.packages.platine
        pkgs.libnotify
      ];
      # Battery level for the fil.
      services.upower.enable = true;
      # The single shell: wallpaper and poster now, fil, feuille and notifications later.
      systemd.user.services.quickshell = session // {
        serviceConfig = {
          ExecStart = "${self'.packages.quickshell}/bin/quickshell";
          Restart = "on-failure";
          RestartSec = 1;
        };
      };
      # Follows Feishin and publishes the playing album for the shell.
      systemd.user.services.platine = session // {
        serviceConfig = {
          ExecStart = "${self'.packages.platine}/bin/platine";
          Restart = "always";
          RestartSec = 5;
        };
      };
    }
  );
  perSystem =
    { pkgs, ... }:
    let
      # Fixed-seed noise tile, read by Qt as a plain PGM: breaks banding in the blurred cover.
      grain = pkgs.runCommand "platine-grain.pgm" { } ''
        LC_ALL=C ${pkgs.gawk}/bin/awk 'BEGIN { srand(42); print "P2\n256 256\n255";
          for (i = 0; i < 65536; i++) print int(rand() * 256) }' > $out
      '';
    in
    {
      packages.quickshell = inputs.wrappers.wrappers.quickshell.wrap {
        inherit pkgs;
        configDir = ./_shell;
        # QML reads these as NixInfo.<key>.
        info = {
          palette = removeAttrs palette [ "ansi" ];
          runtime = "/run/user/1000/platine";
          font = "${pkgs.hanken-grotesk}/share/fonts/truetype/HankenGrotesk-Black.ttf";
          grain = "${grain}";
          pkill = "${pkgs.procps}/bin/pkill";
        };
      };

      packages.platine = pkgs.writeShellApplication {
        name = "platine";
        runtimeInputs = with pkgs; [
          playerctl
          curl
          jq
          coreutils
          findutils
        ];
        text = builtins.readFile ./_platine.sh;
      };

      checks.platine-shell =
        pkgs.runCommand "platine-shell-check"
          {
            nativeBuildInputs = [
              pkgs.nodejs
              pkgs.gnugrep
            ];
          }
          ''
            node ${./_test-accent.mjs} ${./_shell/Accent.js}
            node ${./_test-niri.mjs} ${./_shell/NiriState.js} ${./_test-niri-events.jsonl}
            # Tag text must never reach a rich-text component, and the token-bearing art URL is never read.
            if grep -rnE '^\s*(Text|Label|TextEdit|TextInput|TextArea) \{' ${./_shell} | grep -v PlainText.qml; then
              echo "bare text component outside PlainText.qml" >&2; exit 1
            fi
            if grep -rniE 'arturl|\.metadata|track(Title|Artist|Album)' ${./_shell} ${./_platine.sh}; then
              echo "MPRIS metadata read outside the follower" >&2; exit 1
            fi
            touch $out
          '';
    };
}
