{ self, ... }:
{
  flake.nixosModules.user =
    { config, lib, ... }:
    let
      modules = with self.nixosModules; [
        zsh
      ];
      name = config.user.name;
    in
    {
      imports = modules;

      # The machine's main user, for the modules that need it (config.user.name).
      options.user.name = lib.mkOption {
        type = lib.types.str;
        default = "abel";
        description = "Login of the machine's main user.";
      };

      config = {
        users.mutableUsers = false;
        users.users.${name} = {
          isNormalUser = true;
          uid = 1000;
          description = name;
          extraGroups = [
            "wheel"
            "networkmanager"
            "plugdev"
          ];
          hashedPasswordFile = "/persistent/passwords/${name}";
          openssh.authorizedKeys.keys = [
            "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIP1sdw0bh/AvoLRvvTgIWOSXQ5hTyiHWnSV9GOZVI2Tt abel@thinkpad"
          ];
        };
        users.users.root.hashedPasswordFile = "/persistent/passwords/root";

        # Platine runtime state: files written by its follower, read by niri, kitty and fuzzel.
        systemd.user.tmpfiles.rules = [
          "d %t/platine 0700 - - -"
          "d %t/platine/covers 0700 - - -"
          "f %t/platine/accent.kdl 0600 - - -"
          "f %t/platine/kitty.conf 0600 - - -"
          "f %t/platine/fuzzel.ini 0600 - - -"
        ];
      };
    };
}
