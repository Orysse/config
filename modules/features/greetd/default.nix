{ moduleWithSystem, ... }:
{
  flake.nixosModules.greetd = moduleWithSystem (
    { self', ... }:
    { lib, ... }:
    {
      # Type=idle only waits 5 s; wait for the whole boot so logs stop before the greeter draws.
      systemd.services.greetd.unitConfig.After = [ "multi-user.target" ];

      services.greetd = {
        enable = true;
        # The Platine sequencer (modules/features/platine). Fallback: a TTY login on Ctrl+Alt+F2.
        settings.default_session = {
          command = lib.getExe self'.packages.platine-greeter;
          user = "greeter";
        };
      };
    }
  );
}
