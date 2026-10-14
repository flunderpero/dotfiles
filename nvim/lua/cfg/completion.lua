vim.opt.completeopt = { "menuone", "noinsert", "popup", "fuzzy", "preview" }
-- Show the completion menu automatically as you type, sourced from 'complete'.
vim.opt.autocomplete = true
-- Completion sources: LSP omnifunc (`o`), the current file (`.`), other
-- windows/buffers, and tags. `o` first so LSP candidates rank above buffer words.
vim.opt.complete = { "o", ".", "w", "b", "u", "t" }
vim.opt.pummaxwidth = math.floor(vim.o.columns * 0.5)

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
