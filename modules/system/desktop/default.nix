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
      ];
    in
    {
      imports = modules;
      hardware.bluetooth.enable = true;
    };
}
