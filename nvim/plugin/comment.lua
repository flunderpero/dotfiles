vim.pack.add({ "https://github.com/numToStr/Comment.nvim" }, { load = true })

-- Patch ft.calculate to guard against nil parser. On nvim 0.12,
-- vim.treesitter.get_parser returns nil instead of erroring, which trips
-- ft.calculate's pcall-only check and crashes with "Comment.nvim: nil".
-- See: https://github.com/numToStr/Comment.nvim/pull/518
local ft = require("Comment.ft")
ft.calculate = function(ctx)
	local ok, parser = pcall(vim.treesitter.get_parser, vim.api.nvim_get_current_buf())
	if not ok or not parser then
		return ft.get(vim.bo.filetype, ctx.ctype)
	end
	local lang = ft.contains(parser, {
		ctx.range.srow - 1,
		ctx.range.scol,
		ctx.range.erow - 1,
		ctx.range.ecol,
	}):lang()
	return ft.get(lang, ctx.ctype) or ft.get(vim.bo.filetype, ctx.ctype)
end

require("Comment").setup()

-- Comment.nvim's bundled ft table maps scss/sass to /* */ only.
-- Prefer // for line comments.
ft.set("scss", { "//%s", "/*%s*/" })
ft.set("sass", { "//%s", "/*%s*/" })
