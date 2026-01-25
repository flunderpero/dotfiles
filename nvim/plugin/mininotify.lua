vim.pack.add({"https://github.com/nvim-mini/mini.notify"})

require("mini.notify").setup({
	content = {
		sort = function(notif_arr)
			notif_arr = vim.tbl_filter(function(notif)
				-- Filter out ENOENT errors from Neovim's LSP file watcher
				-- (e.g., gopls watching non-existent vendor dir).
				if notif.msg:match("^watch%.watch: ENOENT") then
					return false
				end
				-- Filter out pyright LSP progress (it spams notifications).
				if notif.data and notif.data.source == "lsp_progress" and notif.data.client_name == "pyright" then
					return false
				end
				return true
			end, notif_arr)
			return MiniNotify.default_sort(notif_arr)
		end,
	},
})
