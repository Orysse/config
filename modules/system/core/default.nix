{ self, inputs, ... }:
{
  flake.nixosModules.core =
    { pkgs, lib, ... }:
    let
      modules = with self.nixosModules; [
        user
        bootloader
        nix
        locale
        zram
      ];
      palette = import ../systemTheme/_palette.nix;
      names = builtins.filter (n: n != "ansi") (builtins.attrNames palette);
      vividTheme = pkgs.writeText "vivid-everforest.yml" (
        builtins.replaceStrings (map (n: "@${n}@") names) (map (n: palette.${n}) names) (
          builtins.readFile ../systemTheme/vivid-everforest.yml
        )
      );
      lsColors = pkgs.runCommand "everforest-ls-colors" { } ''
        ${lib.getExe pkgs.vivid} generate ${vividTheme} > $out
      '';
    in
    {
      imports = modules ++ [ inputs.nix-index-database.nixosModules.nix-index ];
      services.openssh.enable = true;
      programs.nix-index-database.enable = true;
      programs.nix-index-database.comma.enable = true;
      programs.nix-index.enableZshIntegration = false;
      programs.nix-index.enableBashIntegration = false;
      environment.sessionVariables = {
        EDITOR = "nvim";
        COLORTERM = "truecolor";
      };
      # Login-time env for every shell, fish included (it inherits it from the session).
      # LS_COLORS is too long for pam_env; the KUBECONFIG loop is POSIX sh.
      environment.extraInit = ''
        export LS_COLORS='${builtins.readFile lsColors}'
        for f in "$HOME"/.kube/configs/*; do
          [ -e "$f" ] && KUBECONFIG="''${KUBECONFIG:+$KUBECONFIG:}$f"
        done
        unset f
        if [ -n "$KUBECONFIG" ]; then export KUBECONFIG; fi
      '';
      services.earlyoom = {
        enable = true;
        enableNotifications = true;
        extraArgs = [
          "--avoid"
          "^(niri|river|waybar|gpg-agent|systemd)$"
        ];
      };
      environment.systemPackages = with pkgs; [
        btop
        eza
        fd
        git
        lsof
        playerctl
        ripgrep
        sbctl
        unzip
        usbutils
        wget
        zathura
        zoxide
      ];
      system.stateVersion = "26.05";
    };
}
