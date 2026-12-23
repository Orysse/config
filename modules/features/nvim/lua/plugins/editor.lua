require("mini.pairs").setup()
require("mini.surround").setup()
require("mini.ai").setup({ n_lines = 500 })
require("mini.align").setup()
require("mini.indentscope").setup({
  symbol = "│",
  options = { try_as_border = true },
})

require("render-markdown").setup({
  indent = { enabled = false },
  code = { width = "block", position = "left", right_pad = 5, border = "thick" },
  dash = { width = 100 },
  file_types = { "markdown", "quarto" },
})

vim.keymap.set("n", "<leader>ut", function()
  vim.cmd.packadd("nvim.undotree")
  vim.cmd.Undotree()
end, { desc = "Undotree" })
