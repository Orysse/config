{
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.zsh = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      nixpkgs.overlays = [
        (final: prev: {
          zsh = self'.packages.zsh;
        })
      ];
      programs.zsh = {
        enable = true;
        enableCompletion = true;
        enableGlobalCompInit = false;
        enableLsColors = false;
        autosuggestions = {
          enable = true;
          strategy = [
            "history"
            "completion"
          ];
        };
        syntaxHighlighting.enable = true;
        histSize = 10000;
        promptInit = "";
      };
      users.defaultUserShell = pkgs.zsh;
    }
  );
  perSystem =
    {
      pkgs,
      lib,
      self',
      ...
    }:
    let
      starshipInit = pkgs.runCommand "starship-init-zsh" { } ''
        ${lib.getExe pkgs.starship} init zsh > $out
      '';
      zoxideInit = pkgs.runCommand "zoxide-init-zsh" { } ''
        ${lib.getExe pkgs.zoxide} init zsh > $out
      '';
      kubectlCompletion = pkgs.runCommand "kubectl-completion-zsh" { } ''
        ${lib.getExe pkgs.kubectl} completion zsh > $out
      '';
    in
    {
      packages.zsh = inputs.wrappers.wrappers.zsh.wrap {
        inherit pkgs;
        hmSessionVariables = null;
        zshAliases = {
          vim = lib.getExe self'.packages.nvim;
          ls = "${lib.getExe pkgs.eza} --icons=auto";
          la = "${lib.getExe pkgs.eza} --icons=auto --all";
          lst = "${lib.getExe pkgs.eza} --icons=auto --tree";
          tree = "${lib.getExe pkgs.eza} --icons=auto --tree";
          c = "clear";

          d = "podman";
          tf = "tofu";
        };
        zshenv.content = ''
          fpath+=(${pkgs.zsh-completions}/share/zsh/site-functions)

          if [ -z "$SSH_AUTH_SOCK" ]; then
            export SSH_AUTH_SOCK="$(gpgconf --list-dirs agent-ssh-socket)"
          fi
        '';
        zshrc.content = ''
          mkdir -p "$HOME/.local/share/zsh"

          zcompdump="$HOME/.local/share/zsh/zcompdump"
          autoload -Uz compinit
          if [[ -n $zcompdump(#qN.mh+24) ]]; then
            compinit -d "$zcompdump"
          else
            compinit -C -d "$zcompdump"
          fi

          HISTFILE="$HOME/.local/share/zsh/history"
          SAVEHIST=10000
          setopt SHARE_HISTORY HIST_IGNORE_DUPS

          # The wrapper's ZDOTDIR overrides Ghostty's injected one: load its integration by hand.
          if [[ -n $GHOSTTY_RESOURCES_DIR ]]; then
            source "$GHOSTTY_RESOURCES_DIR/shell-integration/zsh/ghostty-integration"
          fi

          source ${pkgs.zsh-defer}/share/zsh-defer/zsh-defer.plugin.zsh
          # zsh-vi-mode rebinds keys on init and would take Ctrl-R back from atuin.
          # Up arrow keeps plain zsh history and ? stays ?: atuin is Ctrl-R only.
          function zvm_after_init() {
            eval "$(atuin init zsh --disable-up-arrow --disable-ai)"
          }
          source ${pkgs.zsh-vi-mode}/share/zsh-vi-mode/zsh-vi-mode.plugin.zsh
          source ${pkgs.nix-zsh-completions}/share/zsh/plugins/nix/nix.plugin.zsh

          ${builtins.readFile starshipInit}
          ${builtins.readFile zoxideInit}

          function __git_prompt_git() {
            GIT_OPTIONAL_LOCKS=0 command git "$@"
          }
          function git_current_branch() {
            local ref
            ref=$(__git_prompt_git symbolic-ref --quiet HEAD 2> /dev/null)
            local ret=$?
            if [[ $ret != 0 ]]; then
              [[ $ret == 128 ]] && return
              ref=$(__git_prompt_git rev-parse --short HEAD 2> /dev/null) || return
            fi
            echo ''${ref#refs/heads/}
          }
          source ${inputs.ohmyzsh}/plugins/git/git.plugin.zsh
          if (( $+commands[kubectl] )); then
            ZSH_CACHE_DIR="$HOME/.local/share/zsh"
            mkdir -p "$ZSH_CACHE_DIR/completions"
            source ${inputs.ohmyzsh}/plugins/kubectl/kubectl.plugin.zsh
          fi

          compdef g=git
          if (( $+commands[kubectl] )); then
            ${builtins.readFile kubectlCompletion}
            compdef _kubectl k
          fi
        '';
      };
    };
}
