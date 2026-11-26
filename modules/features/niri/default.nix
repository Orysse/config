{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
{
  flake.nixosModules.niri = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      programs.niri = {
        enable = true;
        package = self'.packages.niri;
      };
      # programs.niri turns on gnome-keyring, whose ssh agent would race gpg-agent for SSH_AUTH_SOCK.
      services.gnome.gcr-ssh-agent.enable = false;
      environment.systemPackages = [ pkgs.xwayland-satellite ];
    }
  );
  perSystem =
    { pkgs, self', ... }:
    {
      packages.niri = inputs.wrappers.wrappers.niri.wrap {
        inherit pkgs;
        # .content, not .path: the wrapper only runs `niri validate` on the generated file.
        "config.kdl".content =
          builtins.replaceStrings
            [
              "@accent@"
              "@bg0@"
              "@grey@"
              "@quickshell@"
            ]
            [
              "#${palette.accent}"
              "#${palette.bg0}"
              "#${palette.grey}"
              "${self'.packages.quickshell}/bin/quickshell"
            ]
            (builtins.readFile ./config.kdl);
      };
    };
}
