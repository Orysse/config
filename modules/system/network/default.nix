{ ... }: {
  flake.nixosModules.network = { ... }: {
    networking = {
      networkmanager = {
        enable = true;
        dns = "systemd-resolved";
      };
      firewall = {
        enable = true;
        # Chromecast: mDNS discovery replies, and the mkchromecast stream the TV pulls (default port).
        interfaces.wlp2s0 = {
          allowedUDPPorts = [ 5353 ];
          allowedTCPPorts = [ 5000 ];
        };
      };
      nameservers = [
        "1.1.1.1"
        "8.8.8.8"
      ];
    };

    services.resolved.enable = true;
  };
}
