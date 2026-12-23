local directions = {
  h = { tmux = "L", edge = "pane_at_left" },
  j = { tmux = "D", edge = "pane_at_bottom" },
  k = { tmux = "U", edge = "pane_at_top" },
  l = { tmux = "R", edge = "pane_at_right" },
}

local function smart_move(dir)
  local d = directions[dir]
  local winnr_before = vim.fn.winnr()
  vim.cmd("wincmd " .. dir)
  if vim.fn.winnr() ~= winnr_before or vim.env.TMUX == nil then
    return
  end
  local at_edge = vim.fn.system("tmux display-message -p '#{" .. d.edge .. "}'"):gsub("%s+", "") == "1"
  if not at_edge then
    vim.fn.system("tmux select-pane -" .. d.tmux)
  end
end

for key, dir in pairs({ ["<C-h>"] = "h", ["<C-j>"] = "j", ["<C-k>"] = "k", ["<C-l>"] = "l" }) do
  vim.keymap.set("n", key, function() smart_move(dir) end, { desc = "Navigate split/pane" })
  vim.keymap.set("t", key, function()
    vim.cmd("stopinsert")
    smart_move(dir)
  end, { desc = "Navigate split/pane" })
end
