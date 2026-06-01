local golangci = require("lang.golangci")

return {
	cmd = { vim.fs.normalize(vim.fn.expand("~/src/golangci-lint-langserver/golangci-lint-langserver")) },
	filetypes = { "go", "gomod" },
	root_markers = { "go.mod", "go.work", "go.sum", ".git" },
	before_init = function(params, _)
		params.initializationOptions = {
			command = golangci.lsp_command(),
		}
	end,
}
