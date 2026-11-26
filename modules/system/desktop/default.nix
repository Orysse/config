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
        fuzzel
        kanshi
        swaylock
        wob
        waybar
        session
        mako
        platine
        cliphist
        niri
        menus
        atuin
        fish
      ];
    in
    {
      imports = modules;
      hardware.bluetooth.enable = true;
    };
}
