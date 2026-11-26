{ ... }:
{
  flake.nixosModules.firefox =
    { pkgs, ... }:
    let
      ublockOrigin = pkgs.fetchurl {
        url = "https://addons.mozilla.org/firefox/downloads/file/4940584/ublock_origin-1.73.0.xpi";
        sha256 = "bccc51a773150af4af6e1fd62c7bfdeb7238b79ff2381b998fa9f2e38f64786a";
      };
      vimium = pkgs.fetchurl {
        url = "https://addons.mozilla.org/firefox/downloads/file/4717567/vimium_ff-2.4.2.xpi";
        sha256 = "131e2a67580e7ae9125ab19781159e61409fac47b441fc2782aab76396ead196";
      };
      # No official Rosé Pine theme on AMO; this one is the most used, a static theme (colours
      # only, no code). Unsigned home-made themes are refused by release Firefox.
      rosePineTheme = pkgs.fetchurl {
        url = "https://addons.mozilla.org/firefox/downloads/file/4850384/rose_pine_dark_theme-1.7.xpi";
        sha256 = "6d82c77a06ead63432f8769576731189d1fbaa504b19745c0973a535c2634a5d";
      };
    in
    {
      # The default portal wake lock "succeeds" on wlroots without inhibiting anything.
      environment.sessionVariables.MOZ_WAKE_LOCK_TYPE = "WaylandIdleInhibit";

      programs.firefox = {
        enable = true;
        policies = {
          ExtensionSettings = {
            "uBlock0@raymondhill.net" = {
              installation_mode = "force_installed";
              install_url = "file://${ublockOrigin}";
            };
            "{d7742d87-e61d-4b78-b8a1-b469842139fa}" = {
              installation_mode = "force_installed";
              install_url = "file://${vimium}";
            };
            "{84496095-b7ad-496e-bce3-51cca2e43703}" = {
              installation_mode = "force_installed";
              install_url = "file://${rosePineTheme}";
            };
            # The former Everforest theme: removed from existing profiles.
            "{0e5c8ff0-b54b-4bd1-b33e-d5e016e066f0}".installation_mode = "blocked";
          };
        };
      };
    };
}
