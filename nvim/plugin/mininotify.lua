vim.pack.add({"https://github.com/echasnovski/mini.notify"})

require("mini.notify").setup()
vim.notify = require("mini.notify").make_notify()
