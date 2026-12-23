vim.o.completeopt = "menu,menuone,noselect,popup,fuzzy"

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method("textDocument/completion") then
      vim.lsp.completion.enable(true, client.id, args.buf, { autotrigger = true })
    end
  end,
})

local map = vim.keymap.set
local function pum() return vim.fn.pumvisible() == 1 end

map("i", "<C-space>", vim.lsp.completion.get, { desc = "Trigger completion" })
map("i", "<CR>", function()
  return pum() and vim.fn.complete_info({ "selected" }).selected ~= -1 and "<C-y>" or "<CR>"
end, { expr = true })
map("i", "<C-j>", function() return pum() and "<C-n>" or "<C-j>" end, { expr = true })
map("i", "<C-k>", function() return pum() and "<C-p>" or "<C-k>" end, { expr = true })
map({ "i", "s" }, "<Tab>", function()
  if vim.snippet.active({ direction = 1 }) then
    vim.snippet.jump(1)
    return ""
  end
  return pum() and "<C-n>" or "<Tab>"
end, { expr = true })
map({ "i", "s" }, "<S-Tab>", function()
  if vim.snippet.active({ direction = -1 }) then
    vim.snippet.jump(-1)
    return ""
  end
  return pum() and "<C-p>" or "<S-Tab>"
end, { expr = true })
