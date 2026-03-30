-- localpilot_test.lua - Tests for localpilot plugin
-- Run with: NVIM_HEADLESS=1 nvim --headless -u NONE -c "source nvim/plugin/localpilot.lua" -c "source nvim/localpilot_test.lua" -c "qa!"

local function test(name, fn)
	local ok, err = pcall(fn)
	if ok then
		print("PASS: " .. name)
	else
		print("FAIL: " .. name .. " - " .. tostring(err))
		vim.g.localpilot_test_failed = true
	end
end

local function assert_eq(expected, actual, msg)
	if expected ~= actual then
		error((msg or "assertion failed") .. ": expected " .. vim.inspect(expected) .. ", got " .. vim.inspect(actual))
	end
end

local function assert_true(val, msg)
	if not val then
		error((msg or "assertion failed") .. ": expected true, got " .. vim.inspect(val))
	end
end

local function assert_false(val, msg)
	if val then
		error((msg or "assertion failed") .. ": expected false, got " .. vim.inspect(val))
	end
end

local function assert_nil(val, msg)
	if val ~= nil then
		error((msg or "assertion failed") .. ": expected nil, got " .. vim.inspect(val))
	end
end

local function assert_not_nil(val, msg)
	if val == nil then
		error((msg or "assertion failed") .. ": expected non-nil value")
	end
end

local function assert_contains(tbl, key, msg)
	if tbl[key] == nil then
		error((msg or "assertion failed") .. ": table does not contain key " .. vim.inspect(key))
	end
end

print("\n=== Localpilot Tests ===\n")

-- Module loading tests

test("module is loaded and exposed globally", function()
	assert_not_nil(_G.Localpilot)
	assert_eq("table", type(_G.Localpilot))
end)

test("config has required fields with correct defaults", function()
	local cfg = _G.Localpilot.config
	assert_contains(cfg, "backend")
	assert_contains(cfg, "backends")
	assert_contains(cfg, "defaults")

	-- Check defaults
	local defaults = cfg.defaults
	assert_contains(defaults, "enabled")
	assert_contains(defaults, "debug")
	assert_contains(defaults, "max_tokens")
	assert_contains(defaults, "temperature")
	assert_contains(defaults, "context_size")
	assert_contains(defaults, "debounce_ms")
	assert_false(defaults.enabled)

	-- Check get_config merges correctly
	local effective = _G.Localpilot._get_config()
	assert_contains(effective, "endpoint")
	assert_contains(effective, "enabled")
	assert_contains(effective, "max_tokens")
end)

test("public API functions exist", function()
	assert_eq("function", type(_G.Localpilot.request_completion))
	assert_eq("function", type(_G.Localpilot.accept))
	assert_eq("function", type(_G.Localpilot.accept_replace))
	assert_eq("function", type(_G.Localpilot.dismiss))
	assert_eq("function", type(_G.Localpilot.toggle))
	assert_eq("function", type(_G.Localpilot.toggle_debug))
end)

test("user commands exist", function()
	assert_eq(2, vim.fn.exists(":LocalpilotToggle"))
	assert_eq(2, vim.fn.exists(":LocalpilotDebug"))
end)

test("namespace is created", function()
	local ns_id = _G.Localpilot._ns_id
	assert_not_nil(ns_id)
	assert_eq("number", type(ns_id))
end)

-- Toggle tests

test("toggle changes enabled state", function()
	local before = _G.Localpilot.config.defaults.enabled
	_G.Localpilot.toggle()
	assert_eq(not before, _G.Localpilot.config.defaults.enabled)
	_G.Localpilot.toggle()
	assert_eq(before, _G.Localpilot.config.defaults.enabled)
end)

test("toggle_debug changes debug state", function()
	local before = _G.Localpilot.config.defaults.debug
	_G.Localpilot.toggle_debug()
	assert_eq(not before, _G.Localpilot.config.defaults.debug)
	_G.Localpilot.toggle_debug()
	assert_eq(before, _G.Localpilot.config.defaults.debug)
end)

-- Ghost text tests

test("show_ghost_text stores completion and creates extmark", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "hello world" })

	_G.Localpilot._show_ghost_text(bufnr, 0, 5, " there")

	local comp = _G.Localpilot._get_current_completion()
	assert_not_nil(comp)
	assert_eq(bufnr, comp.bufnr)
	assert_eq(0, comp.line)
	assert_eq(5, comp.col)
	assert_eq(" there", comp.text)
	assert_false(comp.is_next_line)

	local marks = vim.api.nvim_buf_get_extmarks(bufnr, _G.Localpilot._ns_id, 0, -1, {})
	assert_true(#marks > 0, "extmark should exist")

	_G.Localpilot._clear_ghost_text()
end)

test("show_ghost_text with empty text does nothing", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "test" })

	_G.Localpilot._clear_ghost_text()
	_G.Localpilot._show_ghost_text(bufnr, 0, 4, "")

	assert_nil(_G.Localpilot._get_current_completion())
end)

test("show_ghost_text with nil text does nothing", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "test" })

	_G.Localpilot._clear_ghost_text()
	_G.Localpilot._show_ghost_text(bufnr, 0, 4, nil)

	assert_nil(_G.Localpilot._get_current_completion())
end)

test("show_ghost_text with is_next_line creates virtual line", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "    indented line" })

	_G.Localpilot._show_ghost_text(bufnr, 0, 0, "next line content", true)

	local comp = _G.Localpilot._get_current_completion()
	assert_not_nil(comp)
	assert_true(comp.is_next_line)
	assert_eq("next line content", comp.text)

	local marks = vim.api.nvim_buf_get_extmarks(bufnr, _G.Localpilot._ns_id, 0, -1, { details = true })
	assert_true(#marks > 0)
	assert_not_nil(marks[1][4].virt_lines, "should use virt_lines for next-line completion")

	_G.Localpilot._clear_ghost_text()
end)

test("clear_ghost_text removes completion and extmarks", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "hello world" })

	_G.Localpilot._show_ghost_text(bufnr, 0, 5, " there")
	assert_not_nil(_G.Localpilot._get_current_completion())

	_G.Localpilot._clear_ghost_text()

	assert_nil(_G.Localpilot._get_current_completion())
	local marks = vim.api.nvim_buf_get_extmarks(bufnr, _G.Localpilot._ns_id, 0, -1, {})
	assert_eq(0, #marks)
end)

-- FIM prompt tests

test("FIM prompt contains correct tokens and context", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
		"def foo():",
		"    return ",
		"",
		"def bar():",
	})

	local prompt = _G.Localpilot._build_fim_prompt(bufnr, 1, 11)

	-- Check for any FIM token format (Qwen, Mellum, or Seed-Coder)
	local has_fim_tokens = prompt:find("fim_prefix") ~= nil or prompt:find("fim%-prefix") ~= nil
	assert_true(has_fim_tokens, "prompt should contain FIM tokens")

	assert_true(prompt:find("def foo%(%)") ~= nil, "prefix should contain code before cursor line")
	assert_true(prompt:find("return ") ~= nil, "prefix should contain current line up to cursor")
	assert_true(prompt:find("def bar%(%)") ~= nil, "suffix should contain code after cursor line")
end)

test("FIM prompt with extra_prefix appends to prefix", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
		"def foo():",
		"    return 42",
	})

	local prompt = _G.Localpilot._build_fim_prompt(bufnr, 1, 13, "\n    ")

	assert_true(prompt:find("return 42\n    ") ~= nil, "extra_prefix should be appended")
end)

-- Accept tests

test("accept inserts inline completion keeping text after cursor", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "hello world", "next line" })
	vim.api.nvim_win_set_cursor(0, { 1, 5 })

	_G.Localpilot._show_ghost_text(bufnr, 0, 5, " there")

	local accepted = _G.Localpilot.accept()
	assert_true(accepted)

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_eq("hello there world", lines[1])
	assert_eq("next line", lines[2])

	local cursor = vim.api.nvim_win_get_cursor(0)
	assert_eq(1, cursor[1])
	assert_eq(11, cursor[2])
end)

test("accept inserts next-line completion as new line", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "    first line", "    third line" })
	vim.api.nvim_win_set_cursor(0, { 1, 14 })

	_G.Localpilot._show_ghost_text(bufnr, 0, 14, "second line", true)

	local accepted = _G.Localpilot.accept()
	assert_true(accepted)

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_eq(3, #lines)
	assert_eq("    first line", lines[1])
	assert_eq("    second line", lines[2])
	assert_eq("    third line", lines[3])

	local cursor = vim.api.nvim_win_get_cursor(0)
	assert_eq(2, cursor[1])
end)

test("accept returns false when no completion", function()
	_G.Localpilot._clear_ghost_text()
	local accepted = _G.Localpilot.accept()
	assert_false(accepted)
end)

test("accept keeps text after cursor (insert mode)", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "function foo(a)" })
	vim.api.nvim_win_set_cursor(0, { 1, 14 })

	_G.Localpilot._show_ghost_text(bufnr, 0, 14, ", b")

	local accepted = _G.Localpilot.accept()
	assert_true(accepted)

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_eq("function foo(a, b)", lines[1])

	local cursor = vim.api.nvim_win_get_cursor(0)
	assert_eq(17, cursor[2])
end)

test("accept_replace removes text after cursor", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "function foo(a)" })
	vim.api.nvim_win_set_cursor(0, { 1, 14 })

	_G.Localpilot._show_ghost_text(bufnr, 0, 14, ", b, c)")

	local accepted = _G.Localpilot.accept_replace()
	assert_true(accepted)

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_eq("function foo(a, b, c)", lines[1])

	local cursor = vim.api.nvim_win_get_cursor(0)
	assert_eq(20, cursor[2])
end)

test("accept_replace returns false when no completion", function()
	_G.Localpilot._clear_ghost_text()
	local accepted = _G.Localpilot.accept_replace()
	assert_false(accepted)
end)

-- Dismiss tests

test("dismiss clears completion", function()
	vim.cmd("enew")
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, { "test" })

	_G.Localpilot._show_ghost_text(bufnr, 0, 4, " completion")
	assert_not_nil(_G.Localpilot._get_current_completion())

	_G.Localpilot.dismiss()
	assert_nil(_G.Localpilot._get_current_completion())
end)

-- Integration tests (require running Ollama)

test("LLM integration: returns completion for code", function()
	_G.Localpilot.config.defaults.enabled = false -- prevent autocmds during setup

	local tmpfile = vim.fn.tempname() .. ".py"
	vim.cmd("edit " .. tmpfile)
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
		"def fibonacci(n):",
		"    if n <= 1:",
		"        return n",
		"    return ",
	})
	vim.api.nvim_win_set_cursor(0, { 4, 11 })

	_G.Localpilot.config.defaults.enabled = true
	_G.Localpilot.request_completion()

	local success = vim.wait(5000, function()
		return _G.Localpilot._get_current_completion() ~= nil
	end, 10)

	assert_true(success, "completion should arrive within 5s")

	local comp = _G.Localpilot._get_current_completion()
	assert_not_nil(comp)
	assert_not_nil(comp.text)
	assert_true(comp.text ~= "", "completion should not be empty")

	print("  Got completion: " .. comp.text)

	_G.Localpilot.dismiss()
	vim.cmd("bdelete!")
end)

test("LLM integration: chained completion after accept", function()
	_G.Localpilot.config.defaults.enabled = false -- prevent autocmds during setup

	local tmpfile = vim.fn.tempname() .. ".py"
	vim.cmd("edit " .. tmpfile)
	local bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, {
		"def greet(name):",
		"    msg = ",
	})
	vim.api.nvim_win_set_cursor(0, { 2, 10 })

	_G.Localpilot.config.defaults.enabled = true
	_G.Localpilot.request_completion()

	local success = vim.wait(5000, function()
		return _G.Localpilot._get_current_completion() ~= nil
	end, 10)
	assert_true(success, "first completion should arrive within 5s")

	local comp1 = _G.Localpilot._get_current_completion()
	assert_not_nil(comp1)
	assert_false(comp1.is_next_line)
	print("  First completion: " .. comp1.text)

	_G.Localpilot.accept()

	local lines_after_first = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_true(lines_after_first[2]:find("msg = ") ~= nil)
	print("  Line after accept: " .. lines_after_first[2])

	local success2 = vim.wait(5000, function()
		return _G.Localpilot._get_current_completion() ~= nil
	end, 10)
	assert_true(success2, "next-line completion should arrive within 5s")

	local comp2 = _G.Localpilot._get_current_completion()
	assert_not_nil(comp2)
	assert_true(comp2.is_next_line)
	print("  Next-line completion: " .. comp2.text)

	_G.Localpilot.accept()

	local lines_after_second = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	assert_eq(3, #lines_after_second)
	print("  Buffer after second accept:")
	for i, l in ipairs(lines_after_second) do
		print("    " .. i .. ": " .. l)
	end

	_G.Localpilot.dismiss()
	vim.cmd("bdelete!")
end)

test("LLM integration: other buffer content influences completion", function()
	_G.Localpilot.config.defaults.enabled = false -- prevent autocmds during setup

	-- Create a buffer with a unique function that the model wouldn't know about
	local helper_file = vim.fn.tempname() .. ".py"
	vim.cmd("edit " .. helper_file)
	local helper_bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(helper_bufnr, 0, -1, false, {
		"def xyzzy_magic_multiply(a, b):",
		"    '''Multiplies two numbers using the xyzzy algorithm'''",
		"    return a * b * 42",
	})

	-- Create main buffer that will use the helper
	local main_file = vim.fn.tempname() .. ".py"
	vim.cmd("edit " .. main_file)
	local main_bufnr = vim.api.nvim_get_current_buf()
	vim.api.nvim_buf_set_lines(main_bufnr, 0, -1, false, {
		"# Use the xyzzy_magic function",
		"result = xyzzy_magic_",
	})
	vim.api.nvim_win_set_cursor(0, { 2, 21 }) -- after "xyzzy_magic_"

	_G.Localpilot.config.defaults.enabled = true
	_G.Localpilot.request_completion()

	local success = vim.wait(5000, function()
		return _G.Localpilot._get_current_completion() ~= nil
	end, 10)
	assert_true(success, "completion should arrive within 5s")

	local comp = _G.Localpilot._get_current_completion()
	assert_not_nil(comp)
	print("  Completion with other buffer: " .. comp.text)

	-- The completion should reference "multiply" since it saw the helper buffer
	assert_true(comp.text:lower():find("multiply") ~= nil, 
		"completion should reference 'multiply' from other buffer, got: " .. comp.text)

	_G.Localpilot.dismiss()
	vim.cmd("bdelete!")
	vim.cmd("buffer " .. helper_bufnr)
	vim.cmd("bdelete!")
end)

-- Summary
print("\n=== Test Summary ===")
if vim.g.localpilot_test_failed then
	print("Some tests FAILED")
	vim.cmd("cq 1")
else
	print("All tests PASSED")
end
