vim.pack.add({ "https://github.com/supermaven-inc/supermaven-nvim" }, { load = true })

require("supermaven-nvim").setup({
	keymaps = {
		accept_suggestion = "<C-u>",
		clear_suggestion = "<C-x>",
		accept_word = "<C-p>",
	},
})
