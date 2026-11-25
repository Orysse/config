{
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.kanshi = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.kanshi ];
      systemd.user.services.kanshi = {
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          ExecStart = "${self'.packages.kanshi}/bin/kanshi";
          Restart = "on-failure";
        };
      };
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.kanshi = inputs.wrappers.lib.wrapPackage [
        { inherit pkgs; }
        {
          package = pkgs.kanshi;
          flags."-c" = ./config;
        }
      ];
    };
}
