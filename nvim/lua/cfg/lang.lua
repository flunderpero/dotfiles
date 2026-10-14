local _M = {}
_M.mason_packages = {}

-- Some languages need to install Mason servers other than LSP.
_M.add_mason_package = function(pkg)
	table.insert(_M.mason_packages, pkg)
end

-- Enable LSP's for languages that don't need more configuration
-- (and thus don't need a `lang_xxx.lua` file).
vim.lsp.enable("asm_lsp")
vim.lsp.enable("html")
vim.lsp.enable("lua_ls")
vim.lsp.enable("terraformls")
vim.lsp.enable("yamlls")
vim.lsp.enable("clangd")

-- CSS
vim.lsp.enable("cssls")
vim.lsp.enable("stylelint_lsp")
vim.lsp.enable("tailwindcss")

-- Python
vim.lsp.enable("pyright")
vim.lsp.enable("ruff")

-- Global diagnostics settings - only highlight really important errors.
vim.diagnostic.config({
	underline = {
		severity = { min = vim.diagnostic.severity.HINT },
	},
	virtual_text = {
		severity = { min = vim.diagnostic.severity.WARN },
	},
	signs = {
		severity = { min = vim.diagnostic.severity.WARN },
	},
})

-- Diagnostic keymaps.
vim.keymap.set("n", "[d", function()
	vim.diagnostic.jump({
		count = -1,
		severity = { min = vim.diagnostic.severity.WARN },
	})
end, { desc = "Diagnostics jump prev" })

vim.keymap.set("n", "]d", function()
	vim.diagnostic.jump({
		count = 1,
		severity = { min = vim.diagnostic.severity.WARN },
	})
end, { desc = "Diagnostics jump next" })

vim.keymap.set("n", "<leader>D", vim.diagnostic.setqflist, { desc = "Diagnostics: Add to quickfix list" })

vim.keymap.set("n", "gd", function()
	vim.diagnostic.open_float({ source = true })
end, { desc = "Diagnostics float" })

vim.keymap.set("n", "gD", function()
	require("fzf-lua").diagnostics_workspace({ severity_limit = vim.diagnostic.severity.WARN })
end, { desc = "Diagnostics workspace" })

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspConfig", {}),
	callback = function(ev)
		-- Enable LSP auto-completion
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		if client and client:supports_method("textDocument/completion") then
			-- local chars = {}
			-- for i = 33, 126 do
			-- 	if i ~= 123 and i ~= 125 then -- skip { }
			-- 		table.insert(chars, string.char(i))
			-- 	end
			-- end
			-- client.server_capabilities.completionProvider.triggerCharacters = chars
			-- No autotrigger: 'autocomplete' drives the popup so it also offers words
			-- from the current file. enable() still applies imports/snippets on accept.
			vim.lsp.completion.enable(true, client.id, ev.buf)

			vim.keymap.set("i", "<C-u>", function()
				if vim.fn.pumvisible() == 1 then
					if vim.fn.complete_info({ "selected" }).selected == -1 then
						return "<C-n>"
					end
					return "<C-y>"
				end
				return "<C-x><C-o>"
			end, { expr = true, noremap = true, desc = "Trigger omni completion / select-or-accept" })

            -- <CR> should dismiss completion (not accept), delegating to autopairs
			-- (replace_keycodes=false because autopairs_cr() returns pre-escaped keys).
			local npairs_ok, npairs = pcall(require, "nvim-autopairs")
			local esc = npairs_ok and npairs.esc
				or function(s)
					return vim.api.nvim_replace_termcodes(s, true, true, true)
				end

			vim.keymap.set("i", "<CR>", function()
				if vim.fn.pumvisible() == 1 then
					if npairs_ok then
						return esc("<C-e>") .. npairs.autopairs_cr()
					end
					return esc("<C-e><CR>")
				end
				if npairs_ok then
					return npairs.autopairs_cr()
				end
				return esc("<CR>")
			end, { expr = true, replace_keycodes = false })
		end

		vim.keymap.set("i", "<C-S>", vim.lsp.buf.signature_help, { desc = "Trigger signature help" })

		-- Buffer local mappings. We want to use `fzf` for everything that would
		-- otherwise populate the quickfix/location list.
		vim.keymap.set(
			"n",
			"<leader>s",
			require("fzf-lua").lsp_document_symbols,
			{ buffer = ev.buf, desc = "LSP symbols" }
		)
		vim.keymap.set(
			"n",
			"<leader>S",
			require("fzf-lua").lsp_workspace_symbols,
			{ buffer = ev.buf, desc = "LSP workspace symbols" }
		)
		vim.keymap.set(
			"n",
			"<leader>m",
			require("fzf-lua").lsp_definitions,
			{ buffer = ev.buf, desc = "LSP declarations" }
		)
		vim.keymap.set(
			"n",
			"gri",
			require("fzf-lua").lsp_implementations,
			{ buffer = ev.buf, desc = "LSP implementations" }
		)
		vim.keymap.set("n", "grt", require("fzf-lua").lsp_typedefs, { buffer = ev.buf, desc = "LSP typedefs" })
		vim.keymap.set("n", "grr", require("fzf-lua").lsp_references, { buffer = ev.buf, desc = "LSP references" })

		-- Remove those pesky "Move to new file" (TS) and
		-- "Browse gopls feature documentation" (Go) actions.
		vim.keymap.set("n", "gra", function()
			vim.lsp.buf.code_action({
				filter = function(action)
					return action.kind ~= "refactor.move" and action.kind ~= "gopls.doc.features"
				end,
			})
		end, { buffer = ev.buf, desc = "LSP code actions" })
	end,
})

return _M
