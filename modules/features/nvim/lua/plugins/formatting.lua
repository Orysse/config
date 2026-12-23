local formatprg = {
  lua = "stylua -",
  sh = "shfmt",
  bash = "shfmt",
}

vim.api.nvim_create_autocmd("FileType", {
  callback = function(args)
    local prg = formatprg[args.match]
    if prg then
      vim.bo[args.buf].formatprg = prg
    end
  end,
})

local function format(buf)
  if vim.bo[buf].formatprg ~= "" then
    local view = vim.fn.winsaveview()
    vim.cmd("silent keepjumps normal! gggqG")
    vim.fn.winrestview(view)
  else
    vim.lsp.buf.format({ bufnr = buf, timeout_ms = 500 })
  end
end

vim.api.nvim_create_autocmd("BufWritePre", {
  callback = function(args)
    if not vim.g.disable_autoformat then
      format(args.buf)
    end
  end,
})

local map = vim.keymap.set

map("n", "<leader>tf", function()
  vim.g.disable_autoformat = not vim.g.disable_autoformat
  vim.notify(vim.g.disable_autoformat and "Format on save disabled" or "Format on save enabled")
end, { desc = "Toggle format on save" })

map("n", "<leader>cf", function() format(0) end, { desc = "Format buffer" })
