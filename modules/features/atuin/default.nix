{
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.atuin = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      environment.systemPackages = [ self'.packages.atuin ];
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.atuin = inputs.wrappers.wrappers.atuin.wrap {
        inherit pkgs;
        settings = {
          auto_sync = false;
          update_check = false;
          style = "compact";
          # Atuin AI sends shell input to a remote service.
          ai.enabled = false;
        };
      };
    };
}
