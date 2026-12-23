{
  inputs,
  moduleWithSystem,
  ...
}:
{
  perSystem =
    {
      pkgs,
      lib,
      system,
      self',
      ...
    }:
    let
      # claude-code is unfree; the perSystem pkgs does not allow it. Scoped predicate.
      unfreePkgs = import inputs.nixpkgs {
        inherit system;
        config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-code";
      };
      # Temporary, see nixpkgs-claude in flake.nix.
      claudePkgs = import inputs.nixpkgs-claude {
        inherit system;
        config.allowUnfreePredicate = pkg: lib.getName pkg == "claude-code";
      };

      # Hooks run outside the sandbox with the user's rights: keep them short,
      # offline, and pin their only dependencies (jq, grep, coreutils) here.
      mkHook =
        name: file:
        pkgs.writeShellScript name ''
          export PATH=${
            lib.makeBinPath [
              pkgs.jq
              pkgs.gnugrep
              pkgs.coreutils
            ]
          }
          ${builtins.readFile file}
        '';
      dangerGuard = mkHook "claude-danger-guard" ./_claude/danger-guard.sh;
      auditLog = mkHook "claude-audit-log" ./_claude/audit-log.sh;
      statusline = mkHook "claude-statusline" ./_claude/statusline.sh;
      # Typechecks with nixpkgs' tsc, never the project's own scripts: hooks run outside the sandbox.
      uiCheck = pkgs.writeShellScript "claude-ui-check" ''
        export PATH=${
          lib.makeBinPath [
            pkgs.jq
            pkgs.gnugrep
            pkgs.coreutils
            pkgs.git
            pkgs.typescript
          ]
        }
        ${builtins.readFile ./_claude/ui-check.sh}
      '';

      plugins = [
        inputs.ponytail
        inputs.egm
        inputs.humanizer
        "${inputs.claude-plugins-official}/plugins/frontend-design"
        ./_claude/front-brief
      ];
    in
    {

      # Claude Code, fully declared: settings, hooks, CLAUDE.md and plugins pinned
      # by flake.lock. Plugins are loaded with --plugin-dir, so nothing is
      # installed under ~/.claude/plugins and /plugin has no marketplace.
      packages.claude = inputs.wrappers.wrappers.claude-code.wrap {
        pkgs = unfreePkgs;
        package = claudePkgs.claude-code;

        pluginDirs = plugins;

        # Browser for JS-only sites (hotel availability). Pinned by nixpkgs in flake.lock,
        # bundled Chromium; --isolated = throwaway in-memory profile, no saved logins or cookies.
        mcpConfig.playwright = {
          type = "stdio";
          command = lib.getExe pkgs.playwright-mcp;
          args = [ "--isolated" ];
        };

        # xdg-open for the login flow: without it the browser never opens (suffix: used only when the system has none).
        runtimePkgs = [ pkgs.xdg-utils ];

        flags."--append-system-prompt-file" = "${./_claude/CLAUDE.md}";

        settings = {
          model = "opus";
          # claude.ai account connectors (Trek, Google, Claude Docs) stay on the web and mobile apps.
          disableClaudeAiConnectors = true;
          modelSettings."claude-sonnet-5-5".effortLevel = "high";
          tui = "fullscreen";
          statusLine = {
            type = "command";
            command = "${statusline}";
          };
          theme = "dark";

          permissions = {
            # The classifier reviews each action; claude-strict asks instead.
            defaultMode = "auto";
            deny = [
              "Read(./.env)"
              "Read(./.env.*)"
              "Read(./**/secrets/**)"
              "Read(./**/*.pem)"
              "Read(./**/*.key)"
              "Read(~/.ssh/**)"
              "Read(~/.aws/**)"
              "Read(~/.gnupg/**)"
              "Read(~/.kube/**)"
              "Read(~/.config/gcloud/**)"
              "Read(~/.docker/config.json)"
              "Read(~/.netrc)"
              # ~ is a tmpfs: backups live in the persisted ~/Documents.
              "Read(~/Documents/claude-backup-*)"
            ];
          };

          sandbox = {
            # On in claude-strict only; the settings below apply there.
            enabled = false;
            failIfUnavailable = true;
            # A failed command can be retried outside the sandbox, after a permission prompt.
            allowUnsandboxedCommands = true;
            # ~/.ssh is hidden from the sandbox, so git over ssh must run outside it.
            excludedCommands = [
              "git push"
              "git push *"
              "git pull"
              "git pull *"
              "git fetch"
              "git fetch *"
              "git clone *"
            ];
            filesystem.denyRead = [
              "~/.ssh"
              "~/.aws"
              "~/.gnupg"
              "~/.kube"
              "~/.config/gcloud"
              "~/.docker/config.json"
              "~/.netrc"
            ];
            # The sandbox blocks unix sockets by default, which breaks every nix command.
            network.allowUnixSockets = [ "/nix/var/nix/daemon-socket/socket" ];
            network.allowedDomains = [
              "github.com"
              "api.github.com"
              "codeload.github.com"
              "raw.githubusercontent.com"
              "objects.githubusercontent.com"
              "registry.npmjs.org"
              "pypi.org"
              "files.pythonhosted.org"
              "cache.nixos.org"
              "nix-community.cachix.org"
              "channels.nixos.org"
              "api.anthropic.com"
              "code.claude.com"
            ];
          };

          hooks = {
            PreToolUse = [
              {
                matcher = "*";
                hooks = [
                  {
                    type = "command";
                    command = "${auditLog}";
                  }
                ];
              }
              {
                matcher = "Bash";
                hooks = [
                  {
                    type = "command";
                    command = "${dangerGuard}";
                  }
                ];
              }
            ];
            Stop = [
              {
                hooks = [
                  {
                    type = "command";
                    command = "${uiCheck}";
                  }
                ];
              }
            ];
            SubagentStart = [
              {
                hooks = [
                  {
                    type = "command";
                    command = "${auditLog}";
                  }
                ];
              }
            ];
          };
        };
      };

      # Same config as `claude` with the bash sandbox on and a prompt for each permission:
      # for untrusted repos or content.
      packages.claude-strict = self'.packages.claude.wrap {
        binName = "claude-strict";
        settings.sandbox.enabled = lib.mkForce true;
        settings.permissions.defaultMode = lib.mkForce "default";
      };
    };

  flake.nixosModules.ai = moduleWithSystem (
    { self', ... }:
    { pkgs, ... }:
    {
      programs.nix-ld = {
        enable = true;
        libraries = [ pkgs.glibc ];
      };

      environment.systemPackages = [
        self'.packages.claude
        self'.packages.claude-strict
        pkgs.nodejs
        pkgs.bun
        pkgs.deepseek-harness
      ];
    }
  );
}
