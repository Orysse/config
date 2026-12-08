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

      # Local plugin written here (no third-party code): LSP servers from the store.
      localLsp = pkgs.runCommand "local-lsp-plugin" { } ''
        mkdir -p $out/.claude-plugin
        cp ${
          pkgs.writeText "plugin.json" (
            builtins.toJSON {
              name = "local-lsp";
              version = "1.0.0";
              description = "LSP servers (pyright, clangd, jdtls, nixd, bash, typescript, css, html) from the nix store";
              author.name = "abel";
              lspServers = {
                pyright = {
                  command = lib.getExe' pkgs.pyright "pyright-langserver";
                  args = [ "--stdio" ];
                  extensionToLanguage = {
                    ".py" = "python";
                    ".pyi" = "python";
                  };
                };
                clangd = {
                  command = lib.getExe' pkgs.clang-tools "clangd";
                  args = [ "--background-index" ];
                  extensionToLanguage = {
                    ".c" = "c";
                    ".h" = "c";
                    ".cpp" = "cpp";
                    ".cc" = "cpp";
                    ".cxx" = "cpp";
                    ".hpp" = "cpp";
                    ".hxx" = "cpp";
                  };
                };
                jdtls = {
                  command = lib.getExe pkgs.jdt-language-server;
                  extensionToLanguage.".java" = "java";
                  startupTimeout = 120000;
                };
                nixd = {
                  command = lib.getExe pkgs.nixd;
                  extensionToLanguage.".nix" = "nix";
                };
                bash = {
                  command = lib.getExe pkgs.bash-language-server;
                  args = [ "start" ];
                  extensionToLanguage = {
                    ".sh" = "shellscript";
                    ".bash" = "shellscript";
                  };
                };
                typescript = {
                  command = lib.getExe pkgs.typescript-language-server;
                  args = [ "--stdio" ];
                  extensionToLanguage = {
                    ".ts" = "typescript";
                    ".tsx" = "typescriptreact";
                    ".js" = "javascript";
                    ".jsx" = "javascriptreact";
                    ".mjs" = "javascript";
                  };
                };
                css = {
                  command = lib.getExe' pkgs.vscode-langservers-extracted "vscode-css-language-server";
                  args = [ "--stdio" ];
                  extensionToLanguage = {
                    ".css" = "css";
                    ".scss" = "scss";
                  };
                };
                html = {
                  command = lib.getExe' pkgs.vscode-langservers-extracted "vscode-html-language-server";
                  args = [ "--stdio" ];
                  extensionToLanguage.".html" = "html";
                };
              };
            }
          )
        } $out/.claude-plugin/plugin.json
      '';

      # Impeccable's design references and agents, without its hooks (they run on every edit)
      # and without its launcher (it downloads an engine binary at run time). The skill falls
      # back to reading the project directly; screenshots go through the Playwright MCP.
      impeccable = pkgs.runCommand "impeccable-plugin" { } ''
        cp -r ${inputs.impeccable}/plugin $out
        chmod -R u+w $out
        rm -r $out/hooks $out/skills/impeccable/scripts/impeccable $out/skills/impeccable/scripts/impeccable.cmd
      '';

      # Full Impeccable for claude-front: hooks and launcher kept, the engine pinned here and
      # passed as IMPECCABLE_BIN so the launcher never downloads. The hash is the one in the
      # repo's skills/impeccable/scripts/engine-checksums.txt for its VERSION; bump both together.
      # Flat fetch (not executable = true, which hashes the NAR) so the hash matches the manifest.
      impeccableEngine = pkgs.runCommand "impeccable-engine" { } ''
        install -Dm755 ${
          pkgs.fetchurl {
            url = "https://github.com/pbakaus/impeccable/releases/download/engine-v0.1.32/impeccable-linux-x64";
            sha256 = "739c719efdca8f93e0c7ce1499588c47d26bbde2f8bb63b093cd6a5ccf6a6913";
          }
        } $out/bin/impeccable
      '';

      # puppeteer-core for Hallmark's render tier (sloplint --render, capture.mjs, picture.mjs): it loads
      # it from HALLMARK_PUPPETEER and drives CHROME_PATH. Pinned by the lockfile next to it; core
      # (not puppeteer) downloads no browser, and scripts are off. Bump: npm install --package-lock-only
      # --ignore-scripts in _puppeteer, then the hash.
      hallmarkPuppeteer = pkgs.buildNpmPackage {
        pname = "hallmark-puppeteer";
        version = "26.0.0";
        src = ./_puppeteer;
        npmDepsHash = "sha256-6l1nazodwYMH17AGY99PZzgU2M7fb0UdJjwemkxamWs=";
        npmFlags = [ "--ignore-scripts" ];
        dontNpmBuild = true;
        installPhase = "mkdir -p $out && cp -r node_modules $out/";
      };

      plugins = imp: [
        inputs.ponytail
        inputs.egm
        inputs.humanizer
        "${inputs.claude-plugins-official}/plugins/claude-md-management"
        "${inputs.claude-plugins-official}/plugins/frontend-design"
        "${inputs.claude-plugins-official}/plugins/playground"
        imp
        inputs.hallmark
        tasteSkill
        uiUxProMax
        designMd
        "${inputs.claude-plugins-official}/external_plugins/context7"
        localLsp
      ];

      # taste-skill without the Stop hook in its SKILL.md frontmatter (node gate.mjs outside the
      # sandbox after every turn); its checker still runs by hand through Bash.
      tasteSkill = pkgs.runCommand "taste-skill-plugin" { } ''
        mkdir -p $out/.claude-plugin $out/skills
        echo '{"name":"taste-skill","version":"2.5.1","description":"Leonxlnx/taste-skill without its Stop hook","author":{"name":"leonxlnx"}}' > $out/.claude-plugin/plugin.json
        cp -r ${inputs.taste-skill}/skills/taste-skill $out/skills/
        chmod -R u+w $out
        sed -i '/^hooks:$/,/^---$/{/^---$/!d}' $out/skills/taste-skill/SKILL.md
        ! grep -q '^hooks:' $out/skills/taste-skill/SKILL.md
      '';

      # ui-ux-pro-max's core skill only (the repo's other six call image APIs, npx, slides); its
      # search scripts are stdlib Python, so the interpreter is pinned in place of a bare `python`.
      uiUxProMax = pkgs.runCommand "ui-ux-pro-max-plugin" { } ''
        mkdir -p $out/.claude-plugin $out/skills
        echo '{"name":"ui-ux-pro-max","version":"2.15.0","description":"nextlevelbuilder/ui-ux-pro-max-skill, core skill only","author":{"name":"nextlevelbuilder"}}' > $out/.claude-plugin/plugin.json
        cp -r ${inputs.ui-ux-pro-max}/.claude/skills/ui-ux-pro-max $out/skills/
        chmod -R u+w $out
        rm -r $out/skills/ui-ux-pro-max/scripts/tests
        s=$out/skills/ui-ux-pro-max
        sed -i "s|python3\? scripts/|${pkgs.python3.interpreter} $s/scripts/|g" $s/SKILL.md
        ! grep -q 'python3\? scripts/' $s/SKILL.md
      '';

      # awesome-design-md is a collection, not a plugin: one skill pointing at its DESIGN.md files.
      designMd = pkgs.runCommand "awesome-design-md-plugin" { } ''
        mkdir -p $out/.claude-plugin $out/skills/design-md
        echo '{"name":"awesome-design-md","version":"1.0.0","description":"DESIGN.md files of known brands from VoltAgent/awesome-design-md","author":{"name":"abel"}}' > $out/.claude-plugin/plugin.json
        cp -r ${inputs.awesome-design-md}/design-md $out/skills/design-md/brands
        cat > $out/skills/design-md/SKILL.md <<'EOF'
        ---
        name: design-md
        description: DESIGN.md design systems (tokens + rationale) reverse-engineered from known brands (Linear, Stripe, Vercel, Apple, Notion...). Use when the user wants a UI in the style of a named brand, or asks for a DESIGN.md reference or starting point.
        ---

        Each `brands/<brand>/DESIGN.md` next to this file is a design system: YAML front matter with
        colors, typography, spacing, radii and components, then prose explaining the choices.
        List `brands/` to pick one, read only the files you need, and copy the chosen one to the
        project root as `DESIGN.md` only when the user agrees. Ignore the READMEs (they link to getdesign.md).
        EOF
      '';

      secureProjectTemplate = pkgs.runCommand "secure-project-template" { } ''
        mkdir -p $out
        cp -rT ${./_claude/template} $out
        chmod -R u+w $out
        cp -r ${inputs.claude-code-ref}/.devcontainer $out/.devcontainer
      '';
    in
    {
      packages.omo = pkgs.stdenvNoCC.mkDerivation (finalAttrs: {
        pname = "omo";
        version = "5.1.58";

        src = pkgs.fetchurl {
          url = "https://github.com/code-yeongyu/oh-my-openagent/releases/download/v${finalAttrs.version}/omo-linux-x64";
          hash = "sha256-V4L6PfHkB0k3VkHxUTBW3zYJyxy6yB6lsVPHOrcveFI=";
        };

        dontUnpack = true;
        dontStrip = true;
        dontPatchELF = true;

        installPhase = ''
          runHook preInstall
          install -Dm755 $src $out/bin/omo
          runHook postInstall
        '';

        meta = {
          description = "OmO, an AI agent harness";
          homepage = "https://github.com/code-yeongyu/oh-my-openagent";
          mainProgram = "omo";
          platforms = [ "x86_64-linux" ];
        };
      });

      packages.new-secure-project = pkgs.writeShellApplication {
        name = "new-secure-project";
        text = ''
          dest=''${1:?usage: new-secure-project <dir>}
          if [ -e "$dest" ] && [ -n "$(ls -A "$dest")" ]; then
            echo "new-secure-project: $dest exists and is not empty" >&2
            exit 1
          fi
          mkdir -p "$dest"
          cp -rT --no-preserve=mode,ownership ${secureProjectTemplate} "$dest"
        '';
      };

      # Claude Code, fully declared: settings, hooks, CLAUDE.md and plugins pinned
      # by flake.lock. Plugins are loaded with --plugin-dir, so nothing is
      # installed under ~/.claude/plugins and /plugin has no marketplace.
      packages.claude = inputs.wrappers.wrappers.claude-code.wrap {
        pkgs = unfreePkgs;

        pluginDirs = plugins impeccable;

        # Remote MCP, nothing to pin or store: sign-in is OAuth 2.1 in the browser (/mcp in
        # Claude Code), and the consent screen on trip.abe.lc picks the scopes.
        mcpConfig.trek = {
          type = "http";
          url = "https://trip.abe.lc/mcp";
        };

        # Figma's hosted MCP, OAuth in the browser like trek. Starter plan: 20 tool calls a month.
        mcpConfig.figma = {
          type = "http";
          url = "https://mcp.figma.com/mcp";
        };

        # Browser for JS-only sites (hotel availability). Pinned by nixpkgs in flake.lock,
        # bundled Chromium; --isolated = throwaway in-memory profile, no saved logins or cookies.
        mcpConfig.playwright = {
          type = "stdio";
          command = lib.getExe pkgs.playwright-mcp;
          args = [ "--isolated" ];
        };

        # NixOS / Home Manager / flake option lookups, so option names are checked, not guessed.
        # No key; queries go to search.nixos.org, noogle, the NixOS wiki and related sites.
        mcpConfig.nixos = {
          type = "stdio";
          command = lib.getExe pkgs.mcp-nixos;
        };

        # xdg-open for the MCP OAuth flow: without it the browser never opens (suffix: used only when the system has none).
        runtimePkgs = [ pkgs.xdg-utils ];

        flags."--append-system-prompt-file" = "${./_claude/CLAUDE.md}";

        settings = {
          model = "sonnet";
          modelSettings."claude-sonnet-5-5".effortLevel = "high";
          tui = "fullscreen";
          statusLine = {
            type = "command";
            command = "${statusline}";
          };
          theme = "dark";

          permissions = {
            defaultMode = "default";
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
            enabled = true;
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

      # Same config as `claude` (deny rules, hooks, plugins, MCP) but no bash sandbox and the
      # auto permission mode (classifier reviews each action). For trusted, supervised runs only.
      packages.claude-auto = self'.packages.claude.wrap {
        binName = "claude-auto";
        settings.sandbox.enabled = lib.mkForce false;
        settings.permissions.defaultMode = lib.mkForce "auto";
      };

      # Same config as `claude` but no bash sandbox, for the design skills' scripts (headless
      # Chromium, image and font fetches), and the full Impeccable, whose hooks run its engine
      # on every Edit/Write and at Stop. Permission prompts stay on: each command is reviewed.
      packages.claude-front = self'.packages.claude.wrap {
        binName = "claude-front";
        pluginDirs = lib.mkForce (plugins "${inputs.impeccable}/plugin");
        settings.env.IMPECCABLE_BIN = "${impeccableEngine}/bin/impeccable";
        settings.sandbox.enabled = lib.mkForce false;
        # taste-skill's checkers look for Chrome at fixed FHS paths, then CHROME_PATH.
        settings.env.CHROME_PATH = lib.getExe pkgs.chromium;
        settings.env.HALLMARK_PUPPETEER = "${hallmarkPuppeteer}";
      };

      # Same config as `claude` (sandbox included) plus a deny on reading any *.log file.
      packages.claude-nolog = self'.packages.claude.wrap {
        binName = "claude-nolog";
        settings.permissions.deny = [ "Read(**/*.log)" ];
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
        self'.packages.claude-auto
        self'.packages.claude-front
        self'.packages.claude-nolog
        self'.packages.new-secure-project
        pkgs.nodejs
        pkgs.bun
        self'.packages.omo
        pkgs.deepseek-harness
      ];
    }
  );
}
