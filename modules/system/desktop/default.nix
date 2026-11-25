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
        river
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
        cliphist
        niri
        menus
        ghostty
        atuin
        fish
      ];
    in
    {
      imports = modules;
      hardware.bluetooth.enable = true;
    };
}
