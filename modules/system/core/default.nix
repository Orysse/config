{ self, inputs, ... }:
{
  flake.nixosModules.core =
    { pkgs, ... }:
    let
      modules = with self.nixosModules; [
        user
        bootloader
        nix
        locale
        zram
      ];
    in
    {
      imports = modules ++ [ inputs.nix-index-database.nixosModules.nix-index ];
      services.openssh.enable = true;
      programs.nix-index-database.enable = true;
      programs.nix-index-database.comma.enable = true;
      programs.nix-index.enableZshIntegration = false;
      programs.nix-index.enableBashIntegration = false;
      services.earlyoom = {
        enable = true;
        enableNotifications = true;
        extraArgs = [
          "--avoid"
          "^(niri|river|waybar|gpg-agent|systemd)$"
        ];
      };
      environment.systemPackages = with pkgs; [
        btop
        eza
        fd
        git
        lsof
        playerctl
        ripgrep
        sbctl
        unzip
        usbutils
        wget
        zathura
        zoxide
      ];
      system.stateVersion = "26.05";
    };
}
