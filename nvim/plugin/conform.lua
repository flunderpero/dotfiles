vim.pack.add({ "https://github.com/stevearc/conform.nvim" }, { load = true })

vim.keymap.set("n", "<leader>pr", function()
	require("conform").format({ async = true })
end)

require("conform").setup({
	formatters_by_ft = {
		go = { "golangci_lint_fmt" },
		html = { "prettierd", "prettier", stop_after_first = true },
		javascript = { "prettierd", "prettier", stop_after_first = true },
		javascriptreact = { "prettierd", "prettier", stop_after_first = true },
		lua = { "stylua" },
		ocaml = { "ocamlformat" },
		terraform = { "tofu_fmt" },
		typescript = { "prettierd", "prettier", stop_after_first = true },
		typescriptreact = { "prettierd", "prettier", stop_after_first = true },
	},
	default_format_opts = {
		lsp_format = "fallback",
	},
	formatters = {
		golangci_lint_fmt = {
			command = function()
				local golangci = require("lang.golangci")
				return golangci.base_command()[1]
			end,
			args = function()
				local golangci = require("lang.golangci")
				local cmd = golangci.base_command()
				local args = {}
				for i = 2, #cmd do
					table.insert(args, cmd[i])
				end
				table.insert(args, "fmt")
				table.insert(args, "--stdin")
				return args
			end,
			stdin = true,
		},
		ocamlformat = {},
	},
})

require("cfg.lang").add_mason_package("stylua")
require("cfg.lang").add_mason_package("prettier")
require("cfg.lang").add_mason_package("prettierd")
