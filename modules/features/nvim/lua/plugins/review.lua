-- Reviewing what an agent wrote: diff overlay on demand, no signs in the gutter.
require("mini.diff").setup({
	view = { style = "sign", signs = { add = "", change = "", delete = "" } },
	mappings = {
		apply = "",
		reset = "",
		textobject = "",
		goto_first = "",
		goto_prev = "",
		goto_next = "",
		goto_last = "",
	},
})
-- Everforest's diff backgrounds barely show, and changed lines are blue on both sides.
-- Here red is the old text, green the new; the bright pair marks the exact words changed.
for group, hl in pairs({
	MiniDiffOverDelete = { bg = "#7a3f47" },
	MiniDiffOverContext = { bg = "#7a3f47" },
	MiniDiffOverChange = { fg = "#2d353b", bg = "#e67e80" },
	MiniDiffOverAdd = { bg = "#3f6245" },
	MiniDiffOverContextBuf = { bg = "#3f6245" },
	MiniDiffOverChangeBuf = { fg = "#2d353b", bg = "#a7c080" },
}) do
	vim.api.nvim_set_hl(0, group, hl)
end
for key, direction in pairs({ ["]c"] = "next", ["[c"] = "prev" }) do
	vim.keymap.set("n", key, function()
		if vim.wo.diff then
			vim.cmd.normal({ vim.v.count1 .. key, bang = true })
		else
			MiniDiff.goto_hunk(direction, { n_times = vim.v.count1 })
		end
	end, { desc = "Go to " .. direction .. " change" })
end
vim.keymap.set("n", "<leader>gd", function() MiniDiff.toggle_overlay(0) end, { desc = "Toggle diff overlay" })

-- @path#L12 or @path#L12-20, the file reference Claude Code understands.
vim.keymap.set({ "n", "x" }, "<leader>cp", function()
	local path = vim.fn.expand("%:.")
	if path == "" then
		return vim.notify("Buffer has no file name", vim.log.levels.WARN)
	end
	local first, last = vim.fn.line("v"), vim.fn.line(".")
	if first > last then
		first, last = last, first
	end
	local ref = ("@%s#L%d"):format(path, first) .. (last > first and "-" .. last or "")
	vim.fn.setreg("+", ref)
	vim.notify("Copied " .. ref)
end, { desc = "Copy file reference for Claude" })
