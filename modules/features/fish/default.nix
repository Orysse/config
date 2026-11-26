{
  inputs,
  moduleWithSystem,
  ...
}:
let
  palette = import ../../system/systemTheme/_palette.nix;
in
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
        # The wrapper runs fish with --no-config: no /etc/fish, no vendor_conf.d (terminal integrations are sourced by hand).
        # The environment comes from the session (/etc/profile via greetd).
        configFile.content = ''
          if status is-interactive
            set -g fish_greeting
            # --no-config also turns on private mode: no fish history, and atuin skips every command.
            set -e fish_private_mode
            set -g fish_history fish
            # --no-config also skips the default theme: without these, nothing is highlighted.
            set -g fish_color_normal ${palette.fg}
            set -g fish_color_command ${palette.green}
            set -g fish_color_keyword ${palette.purple}
            set -g fish_color_quote ${palette.yellow}
            set -g fish_color_redirection ${palette.aqua}
            set -g fish_color_end ${palette.orange}
            set -g fish_color_operator ${palette.aqua}
            set -g fish_color_escape ${palette.aqua}
            set -g fish_color_error ${palette.red}
            set -g fish_color_param ${palette.fg}
            set -g fish_color_option ${palette.blue}
            set -g fish_color_comment ${palette.grey0}
            set -g fish_color_autosuggestion ${palette.grey0}
            set -g fish_color_valid_path --underline
            set -g fish_color_cancel --reverse
            set -g fish_color_search_match --background=${palette.bg2}
            set -g fish_color_selection --background=${palette.bg2}
            set -g fish_pager_color_prefix ${palette.green} --bold
            set -g fish_pager_color_completion ${palette.fg}
            set -g fish_pager_color_description ${palette.grey}
            set -g fish_pager_color_progress ${palette.grey}
            set -g fish_pager_color_selected_background --background=${palette.bg2}
            # --no-config also skips the vendor completions that packages ship (nix, …).
            for d in (string split : -- $XDG_DATA_DIRS)
              set -a fish_complete_path $d/fish/vendor_completions.d
            end
            fish_vi_key_bindings
            # As zsh-vi-mode did: arrows search history by prefix; Ctrl-F and Ctrl-E accept the suggestion.
            for mode in default insert
              bind -M $mode up history-prefix-search-backward
              bind -M $mode down history-prefix-search-forward
            end
            bind -M insert ctrl-f accept-autosuggestion
            bind -M insert ctrl-e end-of-line
            if set -q KITTY_INSTALLATION_DIR
              source "$KITTY_INSTALLATION_DIR/shell-integration/fish/vendor_conf.d/kitty-shell-integration.fish"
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
