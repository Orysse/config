vim.diagnostic.config({ virtual_text = true })

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    vim.keymap.set("n", "gd", vim.lsp.buf.definition, { buffer = args.buf, desc = "Goto Definition" })
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/inlayHint") then
      vim.lsp.inlay_hint.enable(true, { bufnr = args.buf })
    end
  end,
})

vim.keymap.set("n", "<leader>xx", vim.diagnostic.setqflist, { desc = "Diagnostics to quickfix" })
vim.keymap.set("n", "<leader>xX", vim.diagnostic.setloclist, { desc = "Buffer diagnostics to loclist" })

vim.lsp.config("eslint", {
  settings = { workingDirectories = { mode = "auto" } },
})

vim.lsp.config("ruff", {
  on_attach = function(client)
    client.server_capabilities.hoverProvider = false
  end,
})

vim.lsp.config("nixd", {
  settings = { nixd = { formatting = { command = { "nixfmt" } } } },
})

vim.lsp.config("clangd", {
  cmd = {
    "clangd",
    "--background-index",
    "--clang-tidy",
    "--header-insertion=iwyu",
    "--completion-style=detailed",
    "--function-arg-placeholders",
    "--fallback-style=llvm",
  },
  capabilities = { offsetEncoding = { "utf-16" } },
  init_options = {
    usePlaceholders = true,
    completeUnimported = true,
    clangdFileStatus = true,
  },
})

vim.lsp.config("rust_analyzer", {
  settings = { ["rust-analyzer"] = { check = { command = "clippy" } } },
})

vim.lsp.config("yamlls", {
  settings = {
    yaml = {
      validate = true,
      hover = true,
      completion = true,
      schemaStore = { enable = false, url = "" },
      schemas = vim.tbl_extend("force", require("schemastore").yaml.schemas(), {
        kubernetes = { "**/k8s/**/*.y*ml", "**/kubernetes/**/*.y*ml", "**/manifests/**/*.y*ml", "*.k8s.y*ml" },
        ["https://gitlab.com/gitlab-org/gitlab/-/raw/master/app/assets/javascripts/editor/schema/ci.json"] = {
          ".gitlab-ci.yml",
          ".gitlab-ci/**/*.yml",
          ".gitlab-ci/**/*.yaml",
          "gitlab-ci/**/*.yml",
          "gitlab-ci/**/*.yaml",
        },
      }),
    },
  },
})

vim.lsp.config("helm_ls", {
  settings = {
    ["helm-ls"] = {
      yamlls = { path = vim.fn.exepath("yaml-language-server") },
    },
  },
})

vim.lsp.enable({
  "lua_ls",
  "nixd",
  "ts_ls",
  "eslint",
  "basedpyright",
  "ruff",
  "jsonls",
  "gopls",
  "clangd",
  "rust_analyzer",
  "yamlls",
  "helm_ls",
  "tofu_ls",
  "ansiblels",
  "postgres_lsp",
  "bashls",
  "dockerls",
  "docker_compose_language_service",
})
