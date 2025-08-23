vim.lsp.enable("marksman")

vim.api.nvim_create_autocmd("FileType", {
	pattern = "markdown",
	callback = function()
		vim.opt_local.foldmethod = "expr"
		vim.opt_local.foldexpr = "getline(v:lnum)=~'^#'?'>'.len(matchstr(getline(v:lnum),'^#*')):'='"
	end,
})
