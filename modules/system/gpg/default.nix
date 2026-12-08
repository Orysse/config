{ ... }: {
  flake.nixosModules.gpg = { pkgs, ... }: {
    # gpg-agent starts before the session and so knows no display: the GUI pinentry it opens for
    # SSH would fail ("agent refused operation"). Hand it the session environment once at login.
    systemd.user.services.gpg-agent-display = {
      wantedBy = [ "graphical-session.target" ];
      partOf = [ "graphical-session.target" ];
      after = [ "graphical-session.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.gnupg}/bin/gpg-connect-agent updatestartuptty /bye";
      };
    };

    programs.gnupg.agent = {
      enable = true;
      enableSSHSupport = true;
      # GUI prompt: works for terminal, SSH and non-terminal signing alike (curses needs GPG_TTY).
      pinentryPackage = pkgs.pinentry-gnome3;
      settings = {
        default-cache-ttl = 3600;
        max-cache-ttl = 86400;
      };
    };

    environment.etc."gnupg/gpg.conf".text = ''
      personal-cipher-preferences AES256 AES192 AES
      personal-digest-preferences SHA512 SHA384 SHA256
      personal-compress-preferences ZLIB BZIP2 ZIP Uncompressed
      default-preference-list SHA512 SHA384 SHA256 AES256 AES192 AES ZLIB BZIP2 ZIP Uncompressed
      cert-digest-algo SHA512
      s2k-digest-algo SHA512
      s2k-cipher-algo AES256
      charset utf-8
      keyid-format 0xlong
      with-fingerprint
      list-options show-uid-validity
      verify-options show-uid-validity
      require-cross-certification
      require-secmem
      no-symkey-cache
      throw-keyids
      no-comments
      no-emit-version
      no-greeting
      armor
      use-agent
    '';
  };
}
