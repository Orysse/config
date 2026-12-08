{ self, ... }:
{
  flake.nixosModules.desktop =
    { ... }:
    let
      modules = with self.nixosModules; [
        core
        network
        audio
        systemTheme
        fonts
        greetd
        kitty
        firefox
        nvim
        tmux
        starship
        git
        kanshi
        swaylock
        session
        waybar
        fuzzel
        menus
        mako
        wob
        poster
        supersonic
        cliphist
        niri
        atuin
        fish
        btop
        zathura
      ];
    in
    {
      imports = modules;
      hardware.bluetooth.enable = true;
    };
}
