{ ... }: {
  flake.nixosModules.greetd =
    {
      config,
      pkgs,
      lib,
      ...
    }:
    {
      # The console has no 24-bit colors: tuigreet uses ANSI names, mapped to the palette by console.colors.
      # Type=idle only waits 5 s; wait for the whole boot so logs stop before tuigreet draws.
      systemd.services.greetd.unitConfig.After = [ "multi-user.target" ];

      services.greetd = {
        enable = true;
        settings.default_session = {
          command = ''${lib.getExe pkgs.tuigreet} --time --remember --sessions ${config.services.displayManager.sessionData.desktops}/share/wayland-sessions --remember-session --theme "border=darkgray;text=white;prompt=green;time=gray;action=gray;button=green;container=black;input=white;title=white;greet=white"'';
          user = "greeter";
        };
      };
    };
}
