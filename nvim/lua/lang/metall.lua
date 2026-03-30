-- Configuration for the Metall language while we develop it.

-- Add our own filetype.
vim.api.nvim_command("autocmd BufRead,BufNewFile *.met set filetype=metall")

vim.api.nvim_command("autocmd FileType metall setlocal commentstring=--\\ %s")

-- Tree-sitter configuration (Neovim 0.12+ built-in tree-sitter).
-- Add the treesitter directory to runtimepath so Neovim finds parser/ and queries/.
vim.o.runtimepath = vim.o.runtimepath .. ",~/src/pero/metall/treesitter"

-- Register the parser for the metall filetype.
vim.treesitter.language.register("metall", "metall")
