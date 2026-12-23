{
  inputs,
  moduleWithSystem,
  ...
}:
{
  flake.nixosModules.nvim = moduleWithSystem (
    { self', ... }:
    {
      config,
      lib,
      ...
    }:
    {
      options.programs.nvim.java.enable = lib.mkEnableOption "Java/jdtls support in nvim";
      config.environment.systemPackages = [
        (if config.programs.nvim.java.enable then self'.packages.nvim-java else self'.packages.nvim)
      ];
    }
  );

  perSystem =
    {
      pkgs,
      lib,
      ...
    }:
    let
      baseSpecs = {
        everforest.data = pkgs.vimPlugins.everforest;
        mini-nvim.data = pkgs.vimPlugins.mini-nvim;
        render-markdown-nvim.data = pkgs.vimPlugins.render-markdown-nvim;
        treesitter.data = pkgs.vimPlugins.nvim-treesitter.withPlugins (
          p: with p; [
            bash
            c
            cmake
            comment
            cpp
            css
            diff
            dockerfile
            git_config
            gitcommit
            gitignore
            go
            gomod
            hcl
            helm
            html
            ini
            java
            javascript
            jsdoc
            json
            kdl
            lua
            luadoc
            make
            markdown
            markdown_inline
            nix
            python
            query
            regex
            rust
            sql
            ssh_config
            terraform
            toml
            tsx
            typescript
            vim
            vimdoc
            yaml
          ]
        );
        fidget-nvim.data = pkgs.vimPlugins.fidget-nvim;
        schemastore-nvim.data = pkgs.vimPlugins.SchemaStore-nvim;
        nvim-lspconfig.data = pkgs.vimPlugins.nvim-lspconfig;
      };

      javaSpecs = {
        nvim-jdtls.data = pkgs.vimPlugins.nvim-jdtls;
      };

      runtimeTools = with pkgs; [
        wl-clipboard
        ripgrep
        git
        lua-language-server
        nixd
        nixfmt
        typescript-language-server
        vscode-langservers-extracted
        basedpyright
        ruff
        gopls
        clang-tools
        rust-analyzer
        tofu-ls
        helm-ls
        yaml-language-server
        ansible-language-server
        postgres-language-server
        bash-language-server
        shellcheck
        dockerfile-language-server
        docker-compose-language-service
        ansible-lint
        tflint
        kubeconform
        actionlint
        stylua
        shfmt
      ];

      javaRuntimeTools = with pkgs; [
        jdt-language-server
        jdk
      ];

      mkNvim =
        {
          java ? false,
        }:
        inputs.wrappers.wrappers.neovim.wrap {
          inherit pkgs;
          specs = baseSpecs // (lib.optionalAttrs java javaSpecs);
          runtimePkgs = runtimeTools ++ (lib.optionals java javaRuntimeTools);
          settings = {
            block_normal_config = false;
            config_directory = ./.;
          };
          info = {
            inherit java;
          };
        };
    in
    {
      packages.nvim = mkNvim { };
      packages.nvim-java = mkNvim { java = true; };
    };
}
