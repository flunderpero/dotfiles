-- >>> Enable standard LSP's.
vim.lsp.enable("gopls")
vim.lsp.enable("templ")

-- >>> golangci-lint
-- We need to configure the  `golangci-lint` LSP differently, because we first
-- have to determine the correct command which takes a while. We only want to do
-- this once. That's why we have to do this manually (unfortunately).
local _golangci_command = nil
local function golangci_command()
	if _golangci_command ~= nil then
		return _golangci_command
	end

	local function find_command()
		-- Try to use `go tool golangci-lint` if it's available.
		if vim.fn.system("go tool golangci-lint 2>/dev/null"):match("golangci%-lint") then
			return { "go", "tool", "golangci-lint" }
		end

		-- Check for the binary in various locations.
		local paths = { "./tools/golangci-lint", "./golangci-lint" }
		for _, path in ipairs(paths) do
			if vim.fn.executable(path) == 1 then
				return { path }
			end
		end

		-- Fallback to $PATH.
		return { "golangci-lint" }
	end
	_golangci_command = vim.list_extend(
		find_command(),
		{ "run", "--output.json.path=stdout", "--show-stats=false", "--issues-exit-code=1" }
	)
	vim.print(_golangci_command)
	return _golangci_command
end

-- We start the LSP server ourselves, so that `golangci_command()` is only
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
				command = golangci_command(), -- runs only when LSP is started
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
