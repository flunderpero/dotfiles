vim.pack.add({ "https://github.com/stevearc/conform.nvim" }, { load = true })

vim.keymap.set("n", "<leader>pr", function()
	require("conform").format({ async = true })
end)

require("conform").setup({
	formatters_by_ft = {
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
		ocamlformat = {},
	},
})

require("cfg.lang").add_mason_package("stylua")
require("cfg.lang").add_mason_package("prettier")
require("cfg.lang").add_mason_package("prettierd")
