{
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.fish = moduleWithSystem (
    { self', ... }:
    { ... }:
    {
      programs.fish = {
        enable = true;
        package = self'.packages.fish;
      };
      programs.nix-index.enableFishIntegration = false;
    }
  );
  perSystem =
    { pkgs, ... }:
    {
      packages.fish = inputs.wrappers.wrappers.fish.wrap {
        inherit pkgs;
        abbreviations = {
          vim = "nvim";
          ls = "eza --icons=auto";
          la = "eza --icons=auto --all";
          lst = "eza --icons=auto --tree";
          tree = "eza --icons=auto --tree";
          c = "clear";
          d = "podman";
          tf = "tofu";
          k = "kubectl";

          # Same meaning as oh-my-zsh's git plugin.
          g = "git";
          ga = "git add";
          gaa = "git add --all";
          gb = "git branch";
          gc = "git commit --verbose";
          gcmsg = "git commit --message";
          gco = "git checkout";
          gd = "git diff";
          gds = "git diff --staged";
          gl = "git pull";
          gp = "git push";
          gpf = "git push --force-with-lease";
          grb = "git rebase";
          gst = "git status";
          gsw = "git switch";
          glog = "git log --oneline --decorate --graph";
        };
        # The wrapper runs fish with --no-config: no /etc/fish, no vendor_conf.d.
        # The environment comes from the session (/etc/profile via greetd).
        configFile.content = ''
          if status is-interactive
            set -g fish_greeting
            # --no-config also skips the vendor completions that packages ship (nix, …).
            for d in (string split : -- $XDG_DATA_DIRS)
              set -a fish_complete_path $d/fish/vendor_completions.d
            end
            fish_vi_key_bindings
            if set -q GHOSTTY_RESOURCES_DIR
              source "$GHOSTTY_RESOURCES_DIR/shell-integration/fish/vendor_conf.d/ghostty-shell-integration.fish"
            end
            starship init fish | source
            zoxide init fish | source
            # Last, so its Ctrl-R binding survives the vi key bindings.
            atuin init fish --disable-up-arrow --disable-ai | source
          end
        '';
      };
    };
}
