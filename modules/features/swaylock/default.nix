{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.swaylock = moduleWithSystem (
    { self', ... }: { ... }: {
      environment.systemPackages = [ self'.packages.swaylock ];
      security.pam.services.swaylock = { };
    }
  );
  perSystem = { pkgs, ... }: {
    packages.swaylock = inputs.wrappers.wrappers.swaylock.wrap {
      inherit pkgs;
      package = pkgs.swaylock.overrideAttrs (old: {
        patches = (old.patches or [ ]) ++ [ ./fingerprint.patch ];
      });
      flags."--fingerprint" = true;
      settings = {
        color = "${palette.bg0}";
        # The poster (modules/features/poster), which always exists once a session has started.
        image = "/home/abel/.local/state/poster/current.png";
        scaling = "fill";
        indicator-idle-visible = true;
        indicator-radius = 100;
        indicator-thickness = 7;
        font = "IBM Plex Sans";
        font-size = 28;

        inside-color = "${palette.bg0}";
        inside-ver-color = "${palette.bg0}";
        inside-wrong-color = "${palette.bg0}";
        inside-caps-lock-color = "${palette.bg0}";

        text-color = "${palette.grey}";
        text-ver-color = "${palette.green}";
        text-wrong-color = "${palette.red}";
        text-caps-lock-color = "${palette.yellow}";

        ring-color = "${palette.bg2}";
        ring-ver-color = "${palette.green}";
        ring-wrong-color = "${palette.red}";
        ring-caps-lock-color = "${palette.yellow}";

        key-hl-color = "${palette.green}";
        bs-hl-color = "${palette.red}";

        separator-color = "${palette.bg2}";
        indicator-caps-lock = true;

        layout-bg-color = "${palette.bg0}cc";
        layout-border-color = "${palette.bg2}";
        layout-text-color = "${palette.grey}";
      };
    };
  };
}
