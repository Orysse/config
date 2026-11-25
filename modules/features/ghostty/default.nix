{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.ghostty = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.ghostty ];
    }
  );
  perSystem =
    { pkgs, lib, self', ... }:
    {
      packages.ghostty = inputs.wrappers.wrappers.ghostty.wrap {
        inherit pkgs;
        settings = {
          command = lib.getExe self'.packages.fish;
          font-family = "IBM Plex Mono";
          font-size = 16;
          window-decoration = "none";
          confirm-close-surface = true;
          # Installs the xterm-ghostty terminfo on remote hosts, or falls back to xterm-256color.
          shell-integration-features = "ssh-env,ssh-terminfo";

          notify-on-command-finish = "unfocused";
          notify-on-command-finish-after = "10s";
          # Default is bell only; we want a mako notification.
          notify-on-command-finish-action = "no-bell,notify";

          background = "#${palette.bg0}";
          foreground = "#${palette.fg}";
          cursor-color = "#${palette.fg}";
          selection-background = "#${palette.bg3}";
          palette = builtins.genList (i: "${toString i}=#${builtins.elemAt palette.ansi i}") 16;
        };
      };
    };
}
