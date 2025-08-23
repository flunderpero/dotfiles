vim.pack.add({
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter-textobjects", version = "main" },
}, { load = true })

local nvim_treesitter = require("nvim-treesitter")

vim.api.nvim_create_autocmd("PackChanged", {
	callback = function(ev)
		local spec = ev.data.spec
		if spec and spec.name == "nvim-treesitter" and ev.data.kind == "update" then
			vim.schedule(function()
				nvim_treesitter.install({
					"bash",
					"css",
					"dockerfile",
					"gitignore",
					"go",
					"graphql",
					"html",
					"javascript",
					"json",
					"lua",
					"markdown",
					"python",
					"rust",
					"templ",
					"tsx",
					"typescript",
					"vim",
					"yaml",
				})
				nvim_treesitter.update()
			end)
		end
	end,
})

require("nvim-treesitter-textobjects").setup({
	select = {
		lookahead = true,
		selection_modes = {
			["@parameter.outer"] = "v", -- character-wise
			["@block.inner"] = "v", -- character-wise
			["@function.outer"] = "V", -- line-wise so we select a prefix like `export` with it.
			["@class.outer"] = "V", -- line-wise so we select a prefix like `export` with it.
		},
		include_surrounding_whitespace = false,
	},
})

vim.keymap.set({ "x", "o" }, "af", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@function.outer", "textobjects")
end)
vim.keymap.set({ "x", "o" }, "if", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@function.inner", "textobjects")
end)
vim.keymap.set({ "x", "o" }, "ac", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@class.outer", "textobjects")
end)
vim.keymap.set({ "x", "o" }, "ic", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@class.inner", "textobjects")
end)
vim.keymap.set({ "x", "o" }, "ab", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@block.outer", "textobjects")
end)
vim.keymap.set({ "x", "o" }, "ib", function()
	require("nvim-treesitter-textobjects.select").select_textobject("@block.inner", "textobjects")
end)

vim.keymap.set("n", "ti", vim.treesitter.inspect_tree)
vim.keymap.set("n", "th", ":TSHighlightCapturesUnderCursor<CR>")

vim.api.nvim_create_autocmd("BufWrite", {
	pattern = { "*.scm" },
	callback = function()
		require("nvim-treesitter.query").invalidate_query_cache()
		vim.cmd("TSUpdate")
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("UserConfig", { clear = true }),
	callback = function(ev)
		local filetype = ev.match
		local lang = vim.treesitter.language.get_lang(filetype)
		if lang ~= nil and vim.treesitter.language.add(lang) then
			if vim.treesitter.query.get(filetype, "indents") then
				vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
			end
			if vim.treesitter.query.get(filetype, "folds") then
				vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"
			end
			vim.treesitter.start()
		end
	end,
})
