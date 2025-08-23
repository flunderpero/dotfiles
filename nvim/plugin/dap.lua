vim.pack.add({
	"https://github.com/mfussenegger/nvim-dap",
	"https://github.com/rcarriga/nvim-dap-ui",
	"https://github.com/theHamsta/nvim-dap-virtual-text",
	"https://github.com/leoluz/nvim-dap-go",
	"https://github.com/nvim-neotest/nvim-nio",
}, { load = true })

require("cfg.lang").add_mason_package("delve")

require("dap-go").setup()
require("dapui").setup()

require("dap").listeners.after.event_initialized["dapui_config"] = function()
	require("dapui").open()
end
require("dap").listeners.before.event_terminated["dapui_config"] = function()
	require("dapui").close()
end

-- DAP UI
vim.keymap.set("n", "<leader>du", function()
	require("dapui").toggle()
end, { desc = "DAP: Toggle UI" })

-- Breakpoints
vim.keymap.set("n", "<leader>db", function()
	require("dap").toggle_breakpoint()
end, { desc = "DAP: Toggle breakpoint" })

-- Go-specific
vim.keymap.set("n", "<leader>dd", function()
	require("dap-go").debug_test()
end, { desc = "DAP (Go): Debug test" })

vim.keymap.set("n", "<leader>dl", function()
	require("dap-go").debug_last_test()
end, { desc = "DAP (Go): Debug last test" })

-- Execution control
vim.keymap.set("n", "<leader>dc", function()
	require("dap").continue()
end, { desc = "DAP: Continue" })

vim.keymap.set("n", "<leader>dr", function()
	require("dap").run_to_cursor()
end, { desc = "DAP: Run to cursor" })

vim.keymap.set("n", "<leader>dt", function()
	require("dap").terminate()
end, { desc = "DAP: Terminate" })

-- Stepping on arrow keys
vim.keymap.set("n", "<Right>", function()
	require("dap").step_into()
end, { desc = "DAP: Step into" })

vim.keymap.set("n", "<Left>", function()
	require("dap").step_out()
end, { desc = "DAP: Step out" })

vim.keymap.set("n", "<Down>", function()
	require("dap").step_over()
end, { desc = "DAP: Step over" })

vim.keymap.set("n", "<Up>", function()
	require("dap").restart_frame()
end, { desc = "DAP: Restart frame" })
