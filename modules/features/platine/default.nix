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
      # The feuille uses every weight of Hanken Grotesk.
      fonts.packages = [ pkgs.hanken-grotesk ];
      environment.systemPackages = [
        self'.packages.quickshell
        self'.packages.platine
        self'.packages.osd-volume
        self'.packages.osd-brightness
        pkgs.libnotify
      ];
      # Lock screen: a password-only service and a fingerprint-only one, run in parallel.
      security.pam.services.platine-lock.fprintAuth = false;
      security.pam.services."platine-lock-fingerprint".text = ''
        auth required ${pkgs.fprintd}/lib/security/pam_fprintd.so max-tries=-1 timeout=-1
        account include login
        session include login
      '';

      # Battery level for the fil.
      services.upower.enable = true;
      # The single shell: wallpaper and poster now, fil, feuille and notifications later.
      systemd.user.services.quickshell = session // {
        serviceConfig = {
          ExecStart = "${self'.packages.quickshell}/bin/quickshell";
          Restart = "always";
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
    { pkgs, self', ... }:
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
          nmcli = "${pkgs.networkmanager}/bin/nmcli";
          # Spectrum for the feuille equaliser: 48 bars, 0-100, one frame per line.
          cava = "${pkgs.cava}/bin/cava";
          cavaConf = "${pkgs.writeText "platine-cava.conf" ''
            [general]
            bars = 48
            framerate = 30
            sleep_timer = 0
            [input]
            method = pipewire
            source = auto
            [output]
            method = raw
            channels = mono
            raw_target = /dev/stdout
            data_format = ascii
            ascii_max_range = 100
            bar_delimiter = 59
            frame_delimiter = 10
          ''}";
        };
      };

      # Greeter: Quickshell under a bare niri, started by greetd as the greeter user.
      packages.platine-greeter =
        let
          qml = pkgs.runCommand "platine-greeter-qml" { } ''
            mkdir $out
            cp ${./_greeter/shell.qml} $out/shell.qml
            cp ${./_shell/PlainText.qml} $out/PlainText.qml
            cp ${./_shell/Secret.qml} $out/Secret.qml
            cp ${./_shell/LockLayout.qml} $out/LockLayout.qml
          '';
          shell = inputs.wrappers.wrappers.quickshell.wrap {
            inherit pkgs;
            configDir = "${qml}";
            info = {
              palette = removeAttrs palette [ "ansi" ];
              font = "${pkgs.hanken-grotesk}/share/fonts/truetype/HankenGrotesk-Black.ttf";
              grain = "${grain}";
              user = "abel";
              session = "niri-session";
              state = "/var/lib/platine-greeter";
            };
          };
          # Quickshell exits once greetd has the session; niri follows. A crash also ends niri,
          # and greetd restarts the greeter.
          kdl = pkgs.writeText "greeter.kdl" ''
            input {
                keyboard {
                    xkb {
                        layout "us"
                        variant "intl"
                        options "ctrl:nocaps"
                    }
                }
                touchpad {
                    tap
                }
            }
            hotkey-overlay {
                skip-at-startup
            }
            overview {
                backdrop-color "#${palette.bg0}"
            }
            cursor {
                xcursor-theme "BreezeX-RosePine-Linux"
                hide-when-typing
            }
            spawn-at-startup "sh" "-c" "${shell}/bin/quickshell; ${pkgs.niri}/bin/niri msg action quit --skip-confirmation"
          '';
        in
        pkgs.writeShellScriptBin "platine-greeter" ''
          # The VT shows for a moment between the greeter and the session: wipe the boot logs and
          # hide the cursor, so it is a plain bg0 (console colour 0). Logs go to the journal.
          printf '\033c\033[?25l'
          exec ${pkgs.systemd}/bin/systemd-cat -t platine-greeter ${pkgs.niri}/bin/niri -c ${kdl}
        '';

      # Called by niri on volume and brightness keys; the shell draws the indicator.
      packages.osd-volume = pkgs.writeShellApplication {
        name = "osd-volume";
        runtimeInputs = [
          pkgs.wireplumber
          pkgs.gawk
          pkgs.gnugrep
          self'.packages.quickshell
        ];
        text = builtins.readFile ./_osd-volume.sh;
      };
      packages.osd-brightness = pkgs.writeShellApplication {
        name = "osd-brightness";
        runtimeInputs = [
          pkgs.brightnessctl
          self'.packages.quickshell
        ];
        text = builtins.readFile ./_osd-brightness.sh;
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
            if grep -rnE '^\s*(Text|Label|TextEdit|TextInput|TextArea) \{' ${./_shell} ${./_greeter} | grep -v -e PlainText.qml -e Secret.qml; then
              echo "bare text component outside PlainText.qml" >&2; exit 1
            fi
            if grep -rniE 'arturl|\.metadata|track(Title|Artist|Album)' ${./_shell} ${./_platine.sh}; then
              echo "MPRIS metadata read outside the follower" >&2; exit 1
            fi
            touch $out
          '';
    };
}
