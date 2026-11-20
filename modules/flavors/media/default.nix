{ ... }: {
  # Lecteur de musique du homelab : Feishin parle à Navidrome (https://navidrome-api.int.abe.lc, LAN/VPN,
  # compte Navidrome perso : l'API native n'est pas derrière Pocket-ID). Réglages dans ~/.config/feishin,
  # déjà persistant (impermanence garde ~/.config).
  flake.nixosModules.media = { pkgs, ... }: {
    environment.systemPackages = [ pkgs.feishin ];
  };
}
