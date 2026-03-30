-- Local LLM ghost text completion using Ollama or llama-server with FIM (fill-in-middle)

local M = {}

M.config = {
	backend = "llama",

	backends = {
		["llama"] = {
			endpoint = "http://127.0.0.1:11435/infill",
			-- ./serve_llama_qwen3_coder_next.sh        (Qwen3-Coder-Next-Base, 80B MoE, 3B active)
			-- llama-server -m ~/.cache/llama.cpp/DeepSeek-Coder-V2-Lite-Base-Q4_K_M.gguf -np 1 -ngl 99 -c 16384 --port 11435
			-- llama-server --fim-qwen-7b-spec -np 1 --port 11435
		},

		["ollama-qwen-1.5b"] = {
			type = "ollama",
			endpoint = "http://localhost:11434/api/generate",
			model = "qwen2.5-coder:1.5b-base",
		},
		["ollama-qwen-7b"] = {
			type = "ollama",
			endpoint = "http://localhost:11434/api/generate",
			model = "qwen2.5-coder:7b-base",
		},
		["ollama-mellum"] = {
			type = "ollama",
			endpoint = "http://localhost:11434/api/generate",
			model = "JetBrains/Mellum-4b-sft-all",
		},
		["ollama-seed"] = {
			type = "ollama",
			endpoint = "http://localhost:11434/api/generate",
			model = "seed-coder-8b-base",
		},
	},

	-- Default settings (can be overridden per-backend)
	defaults = {
		enabled = false,
		autotrigger = false, -- if false, only activate on C-u, then stay active for insert session
		debug = false,
		max_tokens = 64,
		temperature = 0.3,
		context_size = 16000,
		debounce_ms = 200,
	},
}

-- Get effective config by merging defaults with selected backend
local function get_config()
	local backend_name = M.config.backend
	local backend = M.config.backends[backend_name] or {}
	local defaults = M.config.defaults or {}

	-- Merge: defaults < backend config
	local cfg = {}
	for k, v in pairs(defaults) do
		cfg[k] = v
	end
	for k, v in pairs(backend) do
		cfg[k] = v
	end

	-- Determine backend type: explicit "type" field, or infer from endpoint
	if not cfg.type then
		if cfg.endpoint and cfg.endpoint:find("/infill") then
			cfg.type = "llama-server"
		elseif cfg.endpoint and cfg.endpoint:find("/api/generate") then
			cfg.type = "ollama"
		else
			cfg.type = "llama-server" -- default
		end
	end

	return cfg
end

local FIM_TOKENS = {
	qwen = {
		prefix = "<|fim_prefix|>",
		suffix = "<|fim_suffix|>",
		middle = "<|fim_middle|>",
		stop = { "\n", "<|endoftext|>", "<|fim_prefix|>", "<|fim_suffix|>", "<|fim_middle|>" },
	},
	mellum = {
		prefix = "<fim_prefix>",
		suffix = "<fim_suffix>",
		middle = "<fim_middle>",
		stop = { "\n", "<fim_prefix>", "<fim_suffix>", "<fim_middle>" },
	},
	seed = {
		prefix = "<[fim-prefix]>",
		suffix = "<[fim-suffix]>",
		middle = "<[fim-middle]>",
		stop = { "\n", "<[fim-prefix]>", "<[fim-suffix]>", "<[fim-middle]>" },
	},
}

local function get_fim_tokens(cfg)
	cfg = cfg or get_config()
	local model = (cfg.model or ""):lower()
	if model:find("mellum") then
		return FIM_TOKENS.mellum
	elseif model:find("seed") then
		return FIM_TOKENS.seed
	else
		return FIM_TOKENS.qwen
	end
end

local ns_id = vim.api.nvim_create_namespace("localpilot")
local debounce_timer = nil
local current_completion = nil
local request_in_flight = false
local request_queued = false
local awaiting_next_line = false
local session_active = false -- tracks if localpilot was manually activated this insert session

local function debug_log(msg)
	if not get_config().debug then
		return
	end
	vim.notify("localpilot: " .. msg)
	local f = io.open(vim.fn.stdpath("cache") .. "/localpilot.log", "a")
	if f then
		f:write(os.date("%H:%M:%S") .. " " .. msg .. "\n")
		f:close()
	end
end

local function get_other_buffers_content(current_bufnr, max_size)
	if max_size <= 0 then
		return ""
	end

	local parts = {}
	local total_size = 0

	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if bufnr ~= current_bufnr and vim.api.nvim_buf_is_loaded(bufnr) and vim.bo[bufnr].buflisted then
			local name = vim.api.nvim_buf_get_name(bufnr)
			if name ~= "" and not name:match("^term://") and not name:match("^fugitive://") then
				local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
				local content = table.concat(lines, "\n")
				local short_name = vim.fn.fnamemodify(name, ":t")
				local header = "// " .. short_name .. "\n"
				local entry = header .. content .. "\n\n"

				if total_size + #entry <= max_size then
					table.insert(parts, entry)
					total_size = total_size + #entry
				else
					local remaining = max_size - total_size
					if remaining > #header + 100 then
						table.insert(parts, header .. content:sub(1, remaining - #header - 5) .. "\n...\n\n")
					end
					break
				end
			end
		end
	end

	return table.concat(parts)
end

local cached_suffix = nil
local cached_suffix_bufnr = nil
local cached_suffix_start_line = nil
local cached_other_buffers = nil

local function invalidate_context_cache()
	cached_suffix = nil
	cached_suffix_bufnr = nil
	cached_suffix_start_line = nil
	cached_other_buffers = nil
end

local function build_fim_context(bufnr, line, col, extra_prefix)
	local cfg = get_config()
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local max_size = cfg.context_size

	local prefix_lines = {}
	for i = 1, line do
		table.insert(prefix_lines, lines[i])
	end
	table.insert(prefix_lines, (lines[line + 1] or ""):sub(1, col))
	local prefix = table.concat(prefix_lines, "\n") .. (extra_prefix or "")

	local suffix
	local suffix_start = line + 2
	if cached_suffix and cached_suffix_bufnr == bufnr and suffix_start >= cached_suffix_start_line then
		suffix = cached_suffix
		debug_log("reusing cached suffix")
	else
		local suffix_lines = {}
		local rest_of_line = (lines[line + 1] or ""):sub(col + 1)
		if rest_of_line ~= "" then
			table.insert(suffix_lines, rest_of_line)
		end
		for i = suffix_start, #lines do
			table.insert(suffix_lines, lines[i])
		end
		suffix = table.concat(suffix_lines, "\n")
		cached_suffix = suffix
		cached_suffix_bufnr = bufnr
		cached_suffix_start_line = suffix_start
		debug_log("cached new suffix")
	end

	local total = #prefix + #suffix
	if total > max_size then
		local half = math.floor(max_size / 2)
		if #prefix <= half then
			suffix = suffix:sub(1, max_size - #prefix)
		elseif #suffix <= half then
			prefix = prefix:sub(-(max_size - #suffix))
		else
			prefix = prefix:sub(-half)
			suffix = suffix:sub(1, half)
		end
	end

	local remaining = max_size - #prefix - #suffix
	if remaining > 0 then
		if cached_other_buffers == nil then
			cached_other_buffers = get_other_buffers_content(bufnr, remaining)
			debug_log("cached other buffers context")
		end
		if cached_other_buffers ~= "" then
			prefix = cached_other_buffers .. prefix
		end
	end

	return prefix, suffix
end

-- Build full FIM prompt (for tests and ollama with SPM models)
local function build_fim_prompt(bufnr, line, col, extra_prefix)
	local cfg = get_config()
	local prefix, suffix = build_fim_context(bufnr, line, col, extra_prefix)
	local tok = get_fim_tokens(cfg)
	local model = (cfg.model or ""):lower()
	if model:find("mellum") or model:find("seed") then
		return tok.suffix .. suffix .. tok.prefix .. prefix .. tok.middle
	end
	return tok.prefix .. prefix .. tok.suffix .. suffix .. tok.middle
end

local function clear_ghost_text()
	vim.api.nvim_buf_clear_namespace(vim.api.nvim_get_current_buf(), ns_id, 0, -1)
	current_completion = nil
end

local function show_ghost_text(bufnr, line, col, text, is_next_line)
	if not text or text == "" then
		awaiting_next_line = false
		return
	end
	awaiting_next_line = false

	vim.api.nvim_buf_clear_namespace(bufnr, ns_id, 0, -1)
	current_completion = { bufnr = bufnr, line = line, col = col, text = text, is_next_line = is_next_line or false }

	if is_next_line then
		local current_line = vim.api.nvim_buf_get_lines(bufnr, line, line + 1, false)[1] or ""
		local indent = current_line:match("^%s*") or ""
		vim.api.nvim_buf_set_extmark(bufnr, ns_id, line, 0, {
			virt_lines = { { { indent .. text, "Comment" } } },
		})
	else
		vim.api.nvim_buf_set_extmark(bufnr, ns_id, line, col, {
			virt_text = { { text, "Comment" } },
			virt_text_pos = "inline",
		})
	end
	debug_log("showing ghost: " .. text .. (is_next_line and " (next line)" or ""))
end

local function cancel_debounce()
	if debounce_timer then
		debounce_timer:stop()
		debounce_timer = nil
	end
end

local request_next_line_completion

local function build_ollama_request(cfg, prompt)
	return vim.fn.json_encode({
		model = cfg.model,
		prompt = prompt,
		stream = false,
		options = {
			num_predict = cfg.max_tokens,
			temperature = cfg.temperature,
			stop = get_fim_tokens(cfg).stop,
		},
	})
end

local function build_llama_server_request(cfg, prefix, suffix)
	return vim.fn.json_encode({
		input_prefix = prefix,
		input_suffix = suffix,
		n_predict = cfg.max_tokens,
		temperature = cfg.temperature,
		stop = get_fim_tokens(cfg).stop,
		cache_prompt = true,
	})
end

local function parse_ollama_response(response, elapsed_ms)
	local load_ms = response.load_duration and (response.load_duration / 1e6) or 0
	local prompt_eval_ms = response.prompt_eval_duration and (response.prompt_eval_duration / 1e6) or 0
	local eval_ms = response.eval_duration and (response.eval_duration / 1e6) or 0
	local prompt_tokens = response.prompt_eval_count or 0
	local gen_tokens = response.eval_count or 0
	debug_log(
		string.format(
			"%.0fms total | load: %.0fms | prompt: %.0fms (%d tok) | gen: %.0fms (%d tok)",
			elapsed_ms,
			load_ms,
			prompt_eval_ms,
			prompt_tokens,
			eval_ms,
			gen_tokens
		)
	)
	return response.response
end

local function parse_llama_server_response(response, elapsed_ms)
	local prompt_tokens = response.tokens_evaluated or 0
	local gen_tokens = response.tokens_predicted or 0
	local timings = response.timings or {}
	local prompt_ms = timings.prompt_ms or 0
	local predicted_ms = timings.predicted_ms or 0
	debug_log(
		string.format(
			"%.0fms total | prompt: %.0fms (%d tok) | gen: %.0fms (%d tok)",
			elapsed_ms,
			prompt_ms,
			prompt_tokens,
			predicted_ms,
			gen_tokens
		)
	)
	return response.content
end

local function call_backend(prefix, suffix, bufnr, line, col, is_next_line)
	if request_in_flight then
		debug_log("request already in flight, queuing")
		request_queued = true
		return
	end
	request_in_flight = true
	request_queued = false

	local cfg = get_config()
	local start_time = vim.uv.hrtime()
	local is_ollama = cfg.type == "ollama"
	local endpoint = cfg.endpoint
	local request_body

	if is_ollama then
		local tok = get_fim_tokens(cfg)
		local model = (cfg.model or ""):lower()
		local prompt
		if model:find("mellum") or model:find("seed") then
			prompt = tok.suffix .. suffix .. tok.prefix .. prefix .. tok.middle
		else
			prompt = tok.prefix .. prefix .. tok.suffix .. suffix .. tok.middle
		end
		request_body = build_ollama_request(cfg, prompt)
	else
		request_body = build_llama_server_request(cfg, prefix, suffix)
	end

	debug_log("requesting completion from " .. M.config.backend .. "...")

	vim.system({
		"curl",
		"-s",
		"-X",
		"POST",
		endpoint,
		"-H",
		"Content-Type: application/json",
		"-d",
		request_body,
	}, { text = true }, function(result)
		vim.schedule(function()
			request_in_flight = false
			local elapsed_ms = (vim.uv.hrtime() - start_time) / 1e6

			if request_queued then
				request_queued = false
				debug_log(string.format("completed in %.0fms, but queued request pending", elapsed_ms))
				M.request_completion()
				return
			end

			if result.code ~= 0 then
				debug_log("curl failed: " .. (result.stderr or ""))
				return
			end

			local ok, response = pcall(vim.fn.json_decode, result.stdout or "")
			if not ok or not response then
				debug_log("invalid response: " .. (result.stdout or ""):sub(1, 100))
				return
			end

			local completion
			if is_ollama then
				if not response.response then
					debug_log("no response field")
					return
				end
				completion = parse_ollama_response(response, elapsed_ms)
			else
				if not response.content then
					debug_log("no content field")
					return
				end
				completion = parse_llama_server_response(response, elapsed_ms)
			end

			completion = (completion or ""):gsub("%s+$", "")
			if completion == "" then
				debug_log("empty completion")
				return
			end
			debug_log("got completion: " .. completion)

			local is_headless = #vim.api.nvim_list_uis() == 0
			if not is_headless and vim.fn.mode() ~= "i" then
				debug_log("not in insert mode, discarding")
				return
			end

			local cursor = vim.api.nvim_win_get_cursor(0)
			if vim.api.nvim_get_current_buf() == bufnr and cursor[1] - 1 == line and cursor[2] == col then
				show_ghost_text(bufnr, line, col, completion, is_next_line)
			else
				debug_log("cursor moved, discarding")
			end
		end)
	end)
end

function M.request_completion()
	local cfg = get_config()
	if not cfg.enabled or request_in_flight then
		if request_in_flight then
			debug_log("request in flight, will queue")
			request_queued = true
		end
		return
	end

	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line, col = cursor[1] - 1, cursor[2]
	local prefix, suffix = build_fim_context(bufnr, line, col)
	call_backend(prefix, suffix, bufnr, line, col, false)
end

request_next_line_completion = function()
	local cfg = get_config()
	if not cfg.enabled or request_in_flight then
		if request_in_flight then
			debug_log("request in flight, will queue next line")
			request_queued = true
		end
		return
	end

	awaiting_next_line = true
	debug_log("request_next_line: set awaiting_next_line=true")

	local bufnr = vim.api.nvim_get_current_buf()
	local cursor = vim.api.nvim_win_get_cursor(0)
	local line, col = cursor[1] - 1, cursor[2]
	local current_line = vim.api.nvim_buf_get_lines(bufnr, line, line + 1, false)[1] or ""
	local indent = current_line:match("^%s*") or ""

	local prefix, suffix = build_fim_context(bufnr, line, #current_line, "\n" .. indent)
	call_backend(prefix, suffix, bufnr, line, col, true)
end

local function request_completion_debounced()
	cancel_debounce()
	local cfg = get_config()
	debounce_timer = vim.uv.new_timer()
	debounce_timer:start(
		cfg.debounce_ms,
		0,
		vim.schedule_wrap(function()
			debounce_timer = nil
			M.request_completion()
		end)
	)
end

function M.accept()
	if not current_completion then
		return false
	end

	local comp = current_completion
	clear_ghost_text()

	local current_line = vim.api.nvim_buf_get_lines(comp.bufnr, comp.line, comp.line + 1, false)[1] or ""

	if comp.is_next_line then
		local indent = current_line:match("^%s*") or ""
		local new_line = indent .. comp.text
		vim.api.nvim_buf_set_lines(comp.bufnr, comp.line + 1, comp.line + 1, false, { new_line })
		vim.api.nvim_win_set_cursor(0, { comp.line + 2, #new_line })
		debug_log("accepted next-line completion")
	else
		local before = current_line:sub(1, comp.col)
		local after = current_line:sub(comp.col + 1)
		local new_line = before .. comp.text .. after
		local new_col = comp.col + #comp.text
		vim.api.nvim_buf_set_lines(comp.bufnr, comp.line, comp.line + 1, false, { new_line })
		vim.api.nvim_win_set_cursor(0, { comp.line + 1, new_col })
		debug_log("accepted completion (insert)")
	end

	-- Schedule to allow buffer changes to be fully processed
	vim.schedule(request_next_line_completion)
	return true
end

function M.accept_replace()
	if not current_completion then
		return false
	end

	local comp = current_completion
	clear_ghost_text()

	local current_line = vim.api.nvim_buf_get_lines(comp.bufnr, comp.line, comp.line + 1, false)[1] or ""

	if comp.is_next_line then
		local indent = current_line:match("^%s*") or ""
		local new_line = indent .. comp.text
		vim.api.nvim_buf_set_lines(comp.bufnr, comp.line + 1, comp.line + 1, false, { new_line })
		vim.api.nvim_win_set_cursor(0, { comp.line + 2, #new_line })
		debug_log("accepted next-line completion")
	else
		local new_line = current_line:sub(1, comp.col) .. comp.text
		vim.api.nvim_buf_set_lines(comp.bufnr, comp.line, comp.line + 1, false, { new_line })
		vim.api.nvim_win_set_cursor(0, { comp.line + 1, #new_line })
		debug_log("accepted completion (replace)")
	end

	-- Schedule to allow buffer changes to be fully processed
	vim.schedule(request_next_line_completion)
	return true
end

function M.dismiss()
	cancel_debounce()
	clear_ghost_text()
	request_queued = false
	awaiting_next_line = false
	invalidate_context_cache()
end

function M.toggle()
	M.config.defaults.enabled = not M.config.defaults.enabled
	if not M.config.defaults.enabled then
		M.dismiss()
	end
	vim.notify("Localpilot " .. (M.config.defaults.enabled and "enabled" or "disabled"))
end

function M.toggle_debug()
	M.config.defaults.debug = not M.config.defaults.debug
	vim.notify("Localpilot debug " .. (M.config.defaults.debug and "enabled" or "disabled"))
end

local augroup = vim.api.nvim_create_augroup("localpilot", { clear = true })

vim.api.nvim_create_autocmd("InsertEnter", {
	group = augroup,
	callback = function()
		session_active = false
		local cfg = get_config()
		if cfg.enabled and cfg.autotrigger then
			request_completion_debounced()
		end
	end,
})

vim.api.nvim_create_autocmd("TextChangedI", {
	group = augroup,
	callback = function()
		if awaiting_next_line then
			debug_log("TextChangedI: skipping (awaiting_next_line)")
			return
		end
		debug_log("TextChangedI: clearing and requesting")
		clear_ghost_text()
		local cfg = get_config()
		if cfg.enabled and (cfg.autotrigger or session_active) then
			request_completion_debounced()
		end
	end,
})

vim.api.nvim_create_autocmd("CursorMovedI", {
	group = augroup,
	callback = function()
		if awaiting_next_line then
			debug_log("CursorMovedI: skipping (awaiting_next_line)")
		else
			debug_log("CursorMovedI: clearing")
			clear_ghost_text()
		end
	end,
})

vim.api.nvim_create_autocmd("InsertLeave", {
	group = augroup,
	callback = function()
		M.dismiss()
		session_active = false
	end,
})

vim.keymap.set("i", "<C-u>", function()
	if current_completion then
		vim.schedule(M.accept_replace)
		return ""
	end
	-- Manual activation when autotrigger=false
	local cfg = get_config()
	if cfg.enabled and not cfg.autotrigger then
		if not session_active then
			session_active = true
		end
		vim.schedule(M.request_completion)
		return ""
	end
	return ""
end, { expr = true, noremap = true, desc = "Accept localpilot completion (replace) / activate" })

vim.keymap.set("i", "<C-k>", function()
	if current_completion then
		vim.schedule(M.accept)
		return ""
	end
	return vim.fn.pumvisible() == 1 and "<C-y>" or ""
end, { expr = true, noremap = true, desc = "Accept localpilot completion (insert)" })

vim.keymap.set("i", "<C-x>", M.dismiss, { noremap = true, desc = "Dismiss localpilot completion" })

vim.api.nvim_create_user_command("LocalpilotToggle", M.toggle, {})
vim.api.nvim_create_user_command("LocalpilotDebug", M.toggle_debug, {})

M._clear_ghost_text = clear_ghost_text
M._show_ghost_text = show_ghost_text
M._build_fim_prompt = build_fim_prompt
M._get_config = get_config
M._get_current_completion = function()
	return current_completion
end
M._is_request_in_flight = function()
	return request_in_flight
end
M._ns_id = ns_id

_G.Localpilot = M
return M
