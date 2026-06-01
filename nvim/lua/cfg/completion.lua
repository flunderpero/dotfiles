vim.opt.completeopt = { "menuone", "noinsert", "popup", "fuzzy", "preview" }
-- Include LSP omnifunc (`o`) in generic completion (`<C-n>` / `<C-p>`)
-- and put it first so LSP candidates are prioritized.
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
