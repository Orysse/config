require("mini.pick").setup({
	mappings = {
		down = { char = "<C-j>", func = function() vim.api.nvim_input("<C-n>") end },
		up = { char = "<C-k>", func = function() vim.api.nvim_input("<C-p>") end },
	},
	window = {
		config = function()
			local width, height = math.floor(vim.o.columns * 0.6), math.floor(vim.o.lines * 0.6)
			return {
				anchor = "NW",
				width = width,
				height = height,
				row = math.floor((vim.o.lines - height) / 2) - 1,
				col = math.floor((vim.o.columns - width) / 2) - 1,
				border = "rounded",
			}
		end,
	},
})
require("mini.extra").setup()
vim.ui.select = MiniPick.ui_select

local pick = MiniPick.builtin
local extra = MiniExtra.pickers
local map = vim.keymap.set

map("n", "<leader>ff", pick.files, { desc = "Find files" })
map("n", "<C-p>", extra.git_files, { desc = "Git files" })
map("n", "<leader>fg", extra.oldfiles, { desc = "Recent files" })
map("n", "<leader>fb", pick.buffers, { desc = "Buffers" })
map("n", "<leader>lg", pick.grep_live, { desc = "Live grep" })
map("n", "<leader>sb", function() extra.buf_lines({ scope = "current" }) end, { desc = "Search buffer" })
map("n", "<leader>gc", extra.git_commits, { desc = "Git commits" })
map("n", "<leader>gs", function() extra.git_files({ scope = "modified" }) end, { desc = "Git status" })
map("n", "<leader>gb", extra.git_branches, { desc = "Git branches" })
map("n", "<leader>sh", pick.help, { desc = "Help pages" })
map("n", "<leader>sk", extra.keymaps, { desc = "Keymaps" })
map("n", "<leader>sC", extra.commands, { desc = "Commands" })
map("n", "<leader>:", function() extra.history({ scope = ":" }) end, { desc = "Command history" })
map("n", "<leader>sd", function() extra.diagnostic({ scope = "current" }) end, { desc = "Document diagnostics" })
map("n", "<leader>sD", function() extra.diagnostic({ scope = "all" }) end, { desc = "Workspace diagnostics" })
map("n", "<leader>fs", function() extra.lsp({ scope = "document_symbol" }) end, { desc = "LSP symbols" })
map("n", "<leader>fS", function() extra.lsp({ scope = "workspace_symbol" }) end, { desc = "Workspace symbols" })
