{ ... }: {
  flake.nixosModules.yubikey = { pkgs, ... }: {
    services.pcscd.enable = true;
    # The key only blinks while it waits for a touch: say it with a notification (mako).
    programs.yubikey-touch-detector = {
      enable = true;
      libnotify = true;
    };
    services.udev.packages = [
      pkgs.yubikey-personalization
      pkgs.libu2f-host
    ];

    environment.systemPackages = with pkgs; [
      yubikey-manager
      yubikey-personalization
      yubioath-flutter
      age-plugin-yubikey
    ];
  };
}
