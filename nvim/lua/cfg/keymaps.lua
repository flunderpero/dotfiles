vim.g.mapleader = " "

-- Execute a Lua line or the whole file.
vim.keymap.set("n", "<leader>x", "<cmd>.lua<CR>", { desc = "Execute the current line" })
vim.keymap.set("n", "<leader><leader>x", "<cmd>source %<CR>", { desc = "Execute the current file" })

-- Reset search highlighting.
vim.keymap.set("n", "<leader><ESC>", ":nohl<CR>")

-- Select the last pasted text.
vim.keymap.set("n", "gp", "`[v`]")

-- In visual mode, paste over selection without yanking replaced text.
-- This keeps the unnamed/default register unchanged.
vim.keymap.set("x", "p", '"_dP')
vim.keymap.set("x", "P", '"_dP')

-- Simpler save command.
vim.keymap.set("n", "<leader>w", ":wa<CR>")

-- Disable arrow left/right keys. (up/down are used by completion)
vim.keymap.set({ "n", "i" }, "<left>", "<nop>")
vim.keymap.set({ "n", "i" }, "<right>", "<nop>")

-- Window navigation.
vim.keymap.set("n", "<leader>g", ":1wincmd w<CR>", { silent = true })
vim.keymap.set("n", "<leader>c", ":2wincmd w<CR>", { silent = true })
vim.keymap.set("n", "<leader>r", ":3wincmd w<CR>", { silent = true })
vim.keymap.set("n", "<leader>l", ":4wincmd w<CR>", { silent = true })

-- Terminal: Enter normal mode.
vim.keymap.set("t", "<C-n>", function()
	vim.cmd("stopinsert")
end, { silent = true })

-- Copy absolute file path to clipboard.
vim.keymap.set("n", "<leader>pC", function()
	local path = vim.fn.expand("%:p")
	vim.fn.setreg("+", path)
	vim.notify("Copied absolute path:\n" .. path)
end, { desc = "Copy absolute file path" })

-- Copy relative file path to clipboard.
vim.keymap.set("n", "<leader>pc", function()
	local path = vim.fn.expand("%:.")
	vim.fn.setreg("+", path)
	vim.notify("Copied relative path:\n" .. path)
end, { desc = "Copy relative file path (to cwd)" })
