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
        self'.packages.platine-pinentry
        self'.packages.platine-nd
        pkgs.libnotify
      ];
      # Lock screen: a password-only service and a fingerprint-only one, run in parallel.
      security.pam.services.platine-lock.fprintAuth = false;
      security.pam.services."platine-lock-fingerprint".text = ''
        auth required ${pkgs.fprintd}/lib/security/pam_fprintd.so max-tries=-1 timeout=-1
        account include login
        session include login
      '';

      # gpg-agent asks the YubiKey PIN through the shell (pinentry-curses without it).
      programs.gnupg.agent.pinentryPackage = self'.packages.platine-pinentry;

      # Power button: a short press goes to niri (session screen), a long one powers off.
      services.logind.settings.Login = {
        HandlePowerKey = "ignore";
        HandlePowerKeyLongPress = "poweroff";
      };

      # Battery level for the fil.
      services.upower.enable = true;

      # Navidrome password (owner's account) for the follower: lyrics and file details of the track.
      sops.secrets."api/navidrome" = {
        sopsFile = inputs.nix-secrets + "/secrets/api/navidrome.yaml";
        key = "password";
        owner = "abel";
        mode = "0400";
      };
      # The single shell: wallpaper and poster now, fil, feuille and notifications later.
      systemd.user.services.quickshell = session // {
        serviceConfig = {
          ExecStart = "${self'.packages.quickshell}/bin/quickshell";
          Restart = "always";
          RestartSec = 1;
        };
      };
      # The player: mpv without a window, driven through its socket by platine-nd, seen by the
      # rest of the desktop through MPRIS (mpv-mpris). Its playlist is the queue.
      systemd.user.services.platine-player = session // {
        serviceConfig = {
          ExecStart = "${pkgs.mpv.override { scripts = [ pkgs.mpvScripts.mpris ]; }}/bin/mpv --no-config --idle=yes --no-video --no-terminal --input-ipc-server=%t/platine/mpv.sock --gapless-audio=weak --prefetch-playlist=yes --replaygain=album --cache=yes";
          Restart = "always";
          RestartSec = 2;
        };
      };
      # Follows the player and publishes the playing album for the shell.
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
      # The visual page's shaders, compiled for Qt's RHI (qsb, from qtshadertools: build time only).
      shaders = pkgs.runCommand "platine-shaders" { nativeBuildInputs = [ pkgs.qt6.qtshadertools ]; } ''
        mkdir $out
        for f in ${./_shell/shaders}/*.frag; do
          qsb --glsl "100es,120,150" --hlsl 50 --msl 12 -o $out/$(basename $f).qsb $f
        done
      '';
      grain = pkgs.runCommand "platine-grain.pgm" { } ''
        LC_ALL=C ${pkgs.gawk}/bin/awk 'BEGIN { srand(42); print "P2\n256 256\n255";
          for (i = 0; i < 65536; i++) print int(rand() * 256) }' > $out
      '';
    in
    {
      packages.quickshell = inputs.wrappers.wrappers.quickshell.wrap {
        inherit pkgs;
        configDir = ./_shell;
        # WebP and the other formats beyond JPEG/PNG: Navidrome serves some covers as WebP.
        prefixVar = [ [ "QT_PLUGIN_PATH" ":" "${pkgs.qt6.qtimageformats}/lib/qt-6/plugins" ] ];
        # QML reads these as NixInfo.<key>.
        info = {
          palette = removeAttrs palette [ "ansi" ];
          runtime = "/run/user/1000/platine";
          font = "${pkgs.hanken-grotesk}/share/fonts/truetype/HankenGrotesk-Black.ttf";
          grain = "${grain}";
          shaders = "${shaders}";
          pkill = "${pkgs.procps}/bin/pkill";
          nmcli = "${pkgs.networkmanager}/bin/nmcli";
          niri = "${pkgs.niri}/bin/niri";
          nd = "${self'.packages.platine-nd}/bin/platine-nd";
          cliphist = "${pkgs.cliphist}/bin/cliphist";
          # Launcher actions that outlive the shell, run by niri. Arguments are checked here too.
          launcherAct = "${pkgs.writeShellApplication {
            name = "platine-launcher-act";
            runtimeInputs = [
              pkgs.cliphist
              pkgs.wl-clipboard
              pkgs.jq
              self'.packages.platine-nd
              pkgs.libnotify
              pkgs.coreutils
            ];
            text = ''
              case ''${1:-} in
                copy) printf '%s' "$2" | wl-copy ;;
                # Clipboard entries go by id only: their text never shows up in a command line.
                clip)
                  [[ $2 =~ ^[0-9]{1,12}$ ]] || exit 1
                  cliphist decode "$2" | wl-copy
                  ;;
                album)
                  [[ $2 =~ ^[A-Za-z0-9]{1,40}$ ]] || exit 1
                  # mpv (platine-player) plays it; platine-nd builds the stream URLs.
                  platine-nd album "$2" || notify-send "Lecteur indisponible"
                  ;;
                *) exit 1 ;;
              esac
            '';
          }}/bin/platine-launcher-act";
          # Click on the capture card: annotate the shot. Enter saves over the file and copies.
          captureEdit = "${pkgs.writeShellScript "platine-capture-edit" ''
            exec ${pkgs.satty}/bin/satty --config ${pkgs.writeText "satty.toml" ''
              [general]
              early-exit = true
              initial-tool = "arrow"
              copy-command = "${pkgs.wl-clipboard}/bin/wl-copy"
              actions-on-enter = ["save-to-clipboard", "save-to-file", "exit"]
              actions-on-escape = ["exit"]
              disable-notifications = true
              [font]
              family = "Hanken Grotesk"
              style = "Bold"
              [color-palette]
              palette = ["#${palette.purple}", "#${palette.red}", "#${palette.yellow}", "#${palette.aqua}", "#${palette.fg}", "#${palette.bg0}"]
            ''} --filename "$1" --output-filename "$1"
          ''}";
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
          # The music mode's two channels: 192 bars, the left half is the left channel
          # (high to low), the right half the right channel (low to high).
          cavaStereoConf = "${pkgs.writeText "platine-cava-stereo.conf" ''
            [general]
            bars = 192
            framerate = 40
            sleep_timer = 0
            [input]
            method = pipewire
            source = auto
            [output]
            method = raw
            channels = stereo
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
            cp ${./_shell/Curves.js} $out/Curves.js
          '';
          shell = inputs.wrappers.wrappers.quickshell.wrap {
            inherit pkgs;
            configDir = "${qml}";
            prefixVar = [ [ "QT_PLUGIN_PATH" ":" "${pkgs.qt6.qtimageformats}/lib/qt-6/plugins" ] ];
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

      # YubiKey PIN prompts in the shell; named pinentry so age-plugin-yubikey finds it on PATH.
      packages.platine-pinentry = pkgs.writeShellApplication {
        name = "pinentry";
        runtimeInputs = [
          self'.packages.quickshell
          pkgs.pinentry-curses
          pkgs.coreutils
        ];
        text = builtins.readFile ./_pinentry.sh;
      };

      # The player client's hands: ids in, Navidrome and mpv out (see _platine-nd.sh).
      packages.platine-nd = pkgs.writeShellApplication {
        name = "platine-nd";
        runtimeInputs = with pkgs; [
          curl
          jq
          socat
          util-linux
          findutils
          coreutils
        ];
        text = builtins.readFile ./_subsonic.sh + builtins.readFile ./_platine-nd.sh;
      };

      packages.platine = pkgs.writeShellApplication {
        name = "platine";
        runtimeInputs = with pkgs; [
          playerctl
          self'.packages.platine-nd
          curl
          jq
          coreutils
          findutils
        ];
        text = builtins.readFile ./_subsonic.sh + builtins.readFile ./_platine.sh;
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
            node ${./_test-launch.mjs} ${./_shell/Launch.js}
            node ${./_test-fuzzy.mjs} ${./_shell/Fuzzy.js}
            node ${./_test-eq.mjs} ${./_shell/Eq.js}
            node ${./_test-curves.mjs} ${./_shell/Curves.js}
            bash ${./_test-pinentry.sh} ${./_pinentry.sh}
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
