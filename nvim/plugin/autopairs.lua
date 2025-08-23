vim.pack.add({ "https://github.com/windwp/nvim-autopairs" }, { load = true })

require("nvim-autopairs").setup({
	check_ts = true,
	disable_in_macro = true,
	ts_config = {
		lua = { "string" },
		javascript = { "template_string" },
		java = false,
	},
})
