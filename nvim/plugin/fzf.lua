vim.pack.add({ "https://github.com/ibhagwan/fzf-lua" }, { load = true })

local actions = require("fzf-lua.actions")
require("fzf-lua").setup({
	keymap = {
		fzf = {
			["ctrl-a"] = "toggle-all",
		},
	},
	actions = {
		files = {
			true,
			["ctrl-q"] = actions.file_sel_to_qf,
		},
	},
})

-- Register as UI select.
require("fzf-lua").register_ui_select()

vim.keymap.set("n", "<leader>q", require("fzf-lua").quickfix)
vim.keymap.set("n", "<leader>Rs", require("fzf-lua").resume)
vim.keymap.set("n", "<leader>th", require("fzf-lua").search_history)
vim.keymap.set("n", "<leader>n", function()
	require("fzf-lua").files({ hidden = true, file_ignore_patterns = { "vendor" } })
end)
vim.keymap.set("n", "<leader>f", function()
	require("fzf-lua").live_grep({ hidden = true, file_ignore_patterns = { "vendor" } })
end)
vim.keymap.set("n", "<leader>hl", require("fzf-lua").git_bcommits)
vim.keymap.set("n", "<leader>hL", require("fzf-lua").git_commits)
vim.keymap.set("n", "<leader>ha", require("fzf-lua").git_stash)
vim.keymap.set("n", "<leader>b", function()
	require("fzf-lua").oldfiles({
		cwd_only = true,
		include_current_session = true,
	})
end)
vim.keymap.set("n", "z=", function()
	local word = vim.fn.expand("<cword>")
	local suggestions = vim.fn.spellsuggest(word)
	require("fzf-lua").fzf_exec(suggestions, {
		prompt = "Spelling Suggestions> ",
		actions = {
			["default"] = function(selected)
				vim.cmd("normal! ciw" .. selected[1])
			end,
		},
	})
end)
