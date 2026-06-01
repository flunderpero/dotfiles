-- Shared golangci-lint command detection.
-- Used by both the LSP config (lang/go.lua) and conform formatter.

local M = {}

local _base_command = nil

--- Returns the base command to invoke golangci-lint (without subcommand).
--- The result is cached after the first call.
--- @return string[]
function M.base_command()
	if _base_command ~= nil then
		return _base_command
	end

	-- Try to use `go tool golangci-lint` if it's available.
	if vim.fn.system("go tool golangci-lint 2>/dev/null"):match("golangci%-lint") then
		_base_command = { "go", "tool", "golangci-lint" }
		return _base_command
	end

	-- Check for the binary in various locations.
	local paths = { "./tools/golangci-lint", "./golangci-lint" }
	for _, path in ipairs(paths) do
		if vim.fn.executable(path) == 1 then
			_base_command = { vim.fs.normalize(vim.fn.fnamemodify(path, ":p")) }
			return _base_command
		end
	end

	-- Fallback to $PATH.
	_base_command = { "golangci-lint" }
	return _base_command
end

--- Returns the full command for running golangci-lint as a linter (for LSP).
--- @return string[]
function M.lsp_command()
	local cmd = vim.list_extend(
		vim.deepcopy(M.base_command()),
		{ "run", "--path-mode=abs", "--output.json.path=stdout", "--show-stats=false", "--issues-exit-code=1" }
	)
	return cmd
end

return M
