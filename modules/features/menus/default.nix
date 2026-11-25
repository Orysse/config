{ moduleWithSystem, ... }:
{
  flake.nixosModules.menus = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = with self'.packages; [
        menu-name-workspace
        menu-clipboard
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
    };
}
