{ ... }: {
  flake.nixosModules.audio = { ... }: {
    services.pulseaudio.enable = false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
      # Bit-perfect when possible: the graph follows the stream's rate instead of resampling to 48 kHz
      # (it switches when the device is idle). Platine's Bit-perfect switch can narrow it back at run time.
      extraConfig.pipewire."10-bit-perfect"."context.properties"."default.clock.allowed-rates" = [ 44100 48000 88200 96000 176400 192000 ];
    };
  };
}
