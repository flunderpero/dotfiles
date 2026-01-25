-- >>> Enable standard LSP's.
vim.lsp.enable("gopls")
vim.lsp.enable("templ")

-- >>> golangci-lint
-- We need to configure the golangci-lint LSP differently, because we first
-- have to determine the correct command which takes a while. We only want to do
-- this once. That's why we have to do this manually (unfortunately).
local golangci = require("lang.golangci")

-- We start the LSP server ourselves, so that the command detection is only
-- run when needed.
vim.api.nvim_create_autocmd("FileType", {
	pattern = "go",
	callback = function(args)
		vim.lsp.start({
			name = "golangci_lint_ls",
			cmd = { "golangci-lint-langserver" },
			filetypes = { "go", "gomod" },
			root_markers = { "go.work", "go.sum", ".git" },
			root_dir = vim.fs.dirname(vim.fs.find({ "go.work", "go.sum", ".git" }, { upward = true })[1]),
			init_options = {
				command = golangci.lsp_command(),
			},
		})
	end,
})

-- >>> pr_lint_go
-- Run `go vet` and populate the quickfix list.
function _G.pr_lint_go()
	vim.cmd("wa")
	vim.cmd("compiler go")
	vim.cmd("set errorformat=vet:\\ %f:%l:%c:\\ %m,%-G%.%#")
	vim.cmd("set makeprg=go\\ vet\\ -all\\ ./...")
	vim.cmd("make")
	if not vim.tbl_isempty(vim.fn.getqflist()) then
		local status, fzf_lua = pcall(require, "fzf-lua")
		if not status then
			vim.cmd("copen")
		else
			fzf_lua.quickfix()
		end
	end
end
