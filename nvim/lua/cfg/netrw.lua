vim.g.netrw_banner = 0

-- Open Netrw in the buffer's file directory and move the cursor to the file.
vim.keymap.set("n", "-", function()
	local dir = vim.fn.expand("%:p:h")
	local file = vim.fn.expand("%:t")
	if dir == "" then
		return
	end
	vim.cmd("Explore " .. vim.fn.fnameescape(dir))
	if file ~= "" then
		local pat = "\\V\\^" .. vim.fn.escape(file, "\\") .. "\\$"
		vim.fn.search(pat, "cw")
	end
end, { silent = true, desc = "Netrw: up and select current file" })
