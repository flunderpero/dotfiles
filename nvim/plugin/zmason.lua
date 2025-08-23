-- This module is name `zmason.lua` because it has to be run last.
vim.pack.add({
	"https://github.com/mason-org/mason.nvim",
	"https://github.com/mason-org/mason-lspconfig.nvim",
}, { load = true })

-- Ensure all the external language servers and tools we need
-- for LSP to do its magic are installed.
require("mason").setup()

local ensure_installed = vim.tbl_keys(vim.lsp._enabled_configs)
-- We have to add `golangci_lint_ls` manually, because we don't
-- use `vim.lsp.config(...)` to configure it but rather start it
-- ourselves. See `lang_go.lua`.
table.insert(ensure_installed, "golangci_lint_ls")
require("mason-lspconfig").setup({
	automatic_enable = false,
	ensure_installed = ensure_installed,
})

-- We need to install some servers "by hand".
local function ensure_installed(names)
	local registry = require("mason-registry")
	for _, name in ipairs(names) do
		local ok, pkg = pcall(registry.get_package, name)
		if ok then
			if not pkg:is_installed() then
				pkg:install()
			end
		else
			vim.notify(("mason: package not found: %s"):format(name), vim.log.levels.WARN)
		end
	end
end

local packages = require("cfg.lang").mason_packages
ensure_installed(packages)
