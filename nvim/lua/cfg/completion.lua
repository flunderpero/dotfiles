vim.opt.completeopt = { "menuone", "noinsert", "popup", "fuzzy", "preview" }

-- Use arrow up/down for omnicomplete and wildmenu (cmdline completion).
vim.keymap.set("i", "<Down>", function()
	return vim.fn.pumvisible() == 1 and "<C-n>" or "<Down>"
end, { expr = true })
vim.keymap.set("i", "<Up>", function()
	return vim.fn.pumvisible() == 1 and "<C-p>" or "<Up>"
end, { expr = true })
vim.keymap.set("c", "<Down>", function()
	return vim.fn.wildmenumode() == 1 and "<C-n>" or "<Down>"
end, { expr = true })
vim.keymap.set("c", "<Up>", function()
	return vim.fn.wildmenumode() == 1 and "<C-p>" or "<Up>"
end, { expr = true })

-- Trigger signature help.
local function setup_sig_autotrigger(bufnr)
	-- Collect the trigger chars for signature help that the LSP exposes,
	-- for example `(` and `,` for most C-style languages.
	local triggers = {}
	for _, client in pairs(vim.lsp.get_clients({ bufnr = bufnr })) do
		local p = client.server_capabilities.signatureHelpProvider
		if p then
			for _, ch in ipairs(p.triggerCharacters or {}) do
				triggers[ch] = true
			end
			for _, ch in ipairs(p.retriggerCharacters or {}) do
				triggers[ch] = true
			end
		end
	end
	if vim.tbl_isempty(triggers) then
		return
	end

	-- Trigger the signature help if the currently typed character (`vim.v.char`)
	-- is in the list of triggers.
	vim.api.nvim_create_autocmd("InsertCharPre", {
		buffer = bufnr,
		callback = function()
			if triggers[vim.v.char] then
				vim.schedule(vim.lsp.buf.signature_help)
			end
		end,
	})
end

-- Enable LSP autocompletion and trigger signature help.
vim.api.nvim_create_autocmd("LspAttach", {
	callback = function(ev)
		setup_sig_autotrigger(ev.buf)
		vim.lsp.completion.enable(true, ev.data.client_id, ev.buf, {
			autotrigger = true,
			convert = function(item)
				return { abbr = item.label:gsub("%b()", "") }
			end,
		})
		vim.keymap.set("i", "<C-space>", vim.lsp.completion.get, { desc = "trigger autocompletion" })
	end,
})
