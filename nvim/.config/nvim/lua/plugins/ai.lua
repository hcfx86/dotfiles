vim.pack.add({
	{ src = "https://github.com/carlos-algms/agentic.nvim" },
	{
		src = "https://github.com/saghen/blink.cmp",
		version = vim.version.range("^1"),
	},
	{ src = "https://github.com/moyiz/blink-emoji.nvim" },
})

-- Shared across workstations that sanction different agents, so pick whichever
-- ACP bridge is actually on PATH. See the README for install and auth.
local acp_bridges = {
	{ provider = "claude-agent-acp", command = "claude-agent-acp" },
	{ provider = "kiro-acp", command = "kiro-cli" },
}

local function detect_provider()
	for _, bridge in ipairs(acp_bridges) do
		if vim.fn.executable(bridge.command) == 1 then
			return bridge.provider
		end
	end
	-- none installed: agentic shows its own "not installed" warning on first use
	return acp_bridges[1].provider
end

-- agentic.nvim has no built-in "position depends on window shape" option, and
-- ChatWidget only reads Config.windows.position once, at session-creation
-- time. So this both seeds Config for sessions created from now on and, if a
-- session is already on screen, forces its layout to match via the public
-- rotate_layout() (a same-value 2-element list so it doesn't warn about a
-- single-layout "rotation" and doesn't hit the `#layouts == 1` branch).
-- Terminal cells are roughly twice as tall as wide, so columns > lines * 2 is
-- the point a window reads as wide rather than tall.
local last_position = nil

local function preferred_position()
	return (vim.o.columns > vim.o.lines * 2) and "right" or "bottom"
end

local function sync_agentic_layout()
	local desired = preferred_position()
	if desired == last_position then
		return
	end
	last_position = desired

	require("agentic.config").windows.position = desired

	local ok, SessionRegistry = pcall(require, "agentic.session_registry")
	local session = ok and SessionRegistry.visible_here()
	if session then
		session.widget:rotate_layout({ desired, desired })
	end
end

sync_agentic_layout()

-- FocusLost/FocusGained need terminal focus reporting (wezterm and foot send it;
-- tmux needs `focus-events on`). Without it nvim_focused stays true and no
-- notification is sent.
local nvim_focused = true
vim.api.nvim_create_autocmd({ "FocusGained", "FocusLost" }, {
	group = vim.api.nvim_create_augroup("AgenticFocus", { clear = true }),
	callback = function(ev)
		nvim_focused = ev.event == "FocusGained"
	end,
})

-- Only worth interrupting when the agent is waiting on you and you aren't looking.
local function notify_unfocused(title, body)
	if nvim_focused or vim.fn.executable("notify-send") ~= 1 then
		return
	end
	vim.system({ "notify-send", "--app-name=agentic", title, body })
end

-- Keyed by session_state object identity rather than session_key, so both
-- chat_header (only ever gets a session_state) and the lualine component
-- (goes through widget.session_state) can check it without extra lookups.
-- The hooks are the only public signal for "agent is busy".
local working = {}

-- Hooks only carry session_key, so resolve the matching session_state through
-- the registry once here rather than threading it through every hook site.
local function session_state_for_key(session_key)
	local ok, SessionRegistry = pcall(require, "agentic.session_registry")
	local session = ok and SessionRegistry.get(session_key)
	return session and session.session_state
end

local function redraw_agentic()
	vim.schedule(function()
		vim.cmd("redrawstatus!")
	end)
end

-- Account-wide, not per session. Only claude-agent-acp reports these (in a
-- usage_update's _meta), so nothing shows for Kiro or before the first event.
local rate_limits = {}

-- Token chunks stream constantly and don't change anything the winbar shows.
local NOISY_UPDATES = { agent_message_chunk = true, agent_thought_chunk = true, user_message_chunk = true }

local function escape_statusline(text)
	return (text:gsub("%%", "%%%%"))
end

local LIMIT_ORDER = {
	{ key = "five_hour", label = "5h" },
	{ key = "seven_day", label = "7d" },
	{ key = "seven_day_opus", label = "7d opus" },
	{ key = "seven_day_sonnet", label = "7d sonnet" },
}

-- Unspecified upstream: utilization is treated as a fraction when <= 1, and
-- resetsAt as unix seconds unless it is large enough to be milliseconds.
-- Returns the winbar chip, or "" when nothing is known.
local function format_rate_limits()
	local out = {}
	local warn = false
	for _, limit in ipairs(LIMIT_ORDER) do
		local info = rate_limits[limit.key]
		if info and info.utilization then
			local resets_in
			if info.resetsAt then
				local resets_at = info.resetsAt > 1e12 and info.resetsAt / 1000 or info.resetsAt
				resets_in = resets_at - os.time()
			end
			-- a window that already reset says nothing about the current one
			if resets_in == nil or resets_in > 0 then
				local pct = info.utilization <= 1 and info.utilization * 100 or info.utilization
				warn = warn or info.status ~= "allowed" or pct >= 80
				local text = ("%s %d%%%%"):format(limit.label, math.floor(pct + 0.5))
				if resets_in then
					-- ↻ is an ambiguous-width glyph: some terminals draw it a cell
					-- wider than Neovim's column model expects, which without a
					-- gap here runs the digit that follows into it.
					text = text
						.. (" ↻ %dh%02dm"):format(math.floor(resets_in / 3600), math.floor(resets_in % 3600 / 60))
				end
				table.insert(out, text)
			end
		end
	end
	if #out == 0 then
		return ""
	end
	return (warn and "%#AgenticUsageWarn#" or "%#AgenticUsage#") .. " " .. table.concat(out, "  ") .. " %#AgenticTitle#"
end

-- Fed to agentic.nvim's own window_decoration renderer via the `headers.chat`
-- config hook below, rather than us writing `winbar` for the chat window
-- directly: window_decoration's "has a line plugin already claimed this
-- window?" check is a one-shot, plugin-lifetime cache keyed off whichever
-- window it happens to check first, so an independent writer racing against
-- it goes stale/flickers unpredictably (confirmed: this is what caused the
-- chat winbar to keep reverting to agentic.nvim's plain default title).
-- Riding on its own render pipeline instead means agentic.nvim's existing
-- `schedule_header_refresh()` calls (already wired to usage/mode/config
-- updates in session_manager.lua) keep this fresh, with no writer conflict.
local function chat_header(_, session_state)
	if session_state == nil then
		return "starting…"
	end

	local parts = {}
	if working[session_state] then
		table.insert(parts, "%#AgenticWorking#working…%#AgenticTitle#")
	end
	-- providers that don't expose modes or thought levels never report one
	local thought = session_state:get_thought_level_name()
	if thought then
		table.insert(parts, "effort: " .. escape_statusline(thought))
	end
	local mode = session_state:get_mode_name()
	if mode then
		table.insert(parts, "mode: " .. escape_statusline(mode))
	end

	local context_chip = ""
	local used, size = session_state:get_context_used_raw(), session_state:get_context_size_raw()
	if used and size and size > 0 then
		context_chip = "%#AgenticContext# ctx "
			.. session_state:get_context_used()
			.. "/"
			.. session_state:get_context_size()
			.. " %#AgenticTitle#"
	end

	-- `%<` marks rate limits + context as never-truncate: without it, Vim's
	-- default truncate-from-the-start (see :h 'statusline') cuts into whichever
	-- of the two chips happens to be widest that redraw, making them appear to
	-- alternate in the chat window's narrow winbar.
	return format_rate_limits() .. context_chip .. "%< " .. table.concat(parts, "  ")
end

require("agentic").setup({
	provider = detect_provider(),
	-- only offer the bridges that are installed, not all thirteen
	provider_switcher = { hide_unhealthy_providers = true },
	diff_preview = { layout = "inline" },
	headers = { chat = chat_header },
	hooks = {
		on_create_session_response = redraw_agentic,
		on_prompt_submit = function(data)
			local state = session_state_for_key(data.session_key)
			if state then
				working[state] = true
			end
			redraw_agentic()
		end,
		on_session_update = function(data)
			local info = data.update._meta and data.update._meta["_claude/rateLimit"]
			if info and info.rateLimitType then
				rate_limits[info.rateLimitType] = info
			end
			if not NOISY_UPDATES[data.update.sessionUpdate] then
				redraw_agentic()
			end
		end,
		on_request_permission = function(data)
			local tool = data.request.toolCall
			notify_unfocused("Agent needs approval", tool.title or tool.kind or "action")
		end,
		on_response_complete = function(data)
			local state = session_state_for_key(data.session_key)
			if state then
				working[state] = nil
			end
			redraw_agentic()
			notify_unfocused(data.success and "Agent finished" or "Agent failed", vim.fs.basename(vim.fn.getcwd()))
		end,
		-- The agent writes to disk behind nvim's back; pick the change up now
		-- instead of waiting for the next focus event.
		on_file_edit = function()
			vim.schedule(function()
				vim.cmd("silent! checktime")
			end)
		end,
	},
})

vim.keymap.set({ "n", "v" }, "<leader>a", function()
	require("agentic").toggle()
end, { desc = "Toggle Agentic chat" })

vim.keymap.set({ "n", "v" }, "<leader>ca", function()
	require("agentic").add_selection_or_file_to_context()
end, { desc = "Add selection or file to Agentic context" })

vim.keymap.set("n", "<leader>cn", function()
	require("agentic").new_session()
end, { desc = "Start a new Agentic session" })

-- Reaches the sessions persisted for this cwd, unlike the plugin's own `\l`,
-- which only lists sessions live in this instance. Needs ACP `session/list`; see
-- the README for the kiro-cli workaround.
vim.keymap.set("n", "<leader>cr", function()
	require("agentic").restore_session()
end, { desc = "Restore a previous Agentic session" })

vim.keymap.set("n", "<leader>cx", function()
	require("agentic").stop_generation()
end, { desc = "Stop Agentic generation" })

vim.keymap.set("n", "<leader>cp", function()
	require("agentic").switch_provider()
end, { desc = "Switch Agentic provider" })

vim.keymap.set("n", "<leader>cs", function()
	require("agentic").select_session()
end, { desc = "Pick a live Agentic session" })

-- <leader>cd/<leader>cl are taken by plugins/linting.lua
vim.keymap.set("n", "<leader>ce", function()
	require("agentic").add_current_line_diagnostics()
end, { desc = "Add line diagnostics to Agentic context" })

vim.keymap.set("n", "<leader>cE", function()
	require("agentic").add_buffer_diagnostics()
end, { desc = "Add buffer diagnostics to Agentic context" })

-- Looked up by bufnr since lualine components only ever get a buffer to key
-- off, not a window; used below for the model/provider/working chips.
local function agentic_widget(bufnr)
	local ok, registry = pcall(require, "agentic.ui.widget_registry")
	return ok and registry.get(bufnr) or nil
end

local function model_component()
	local widget = agentic_widget(vim.api.nvim_get_current_buf())
	local state = widget and widget.session_state
	if state == nil then
		return ""
	end
	-- nil while the session is still starting up, or for an unlisted model id
	local name = state:get_model_name() or "unknown"
	-- agentic.nvim's model list marks its default with this; redundant on a badge
	return (name:gsub("%s*%(recommended%)%s*$", ""))
end

local function provider_component()
	local widget = agentic_widget(vim.api.nvim_get_current_buf())
	local state = widget and widget.session_state
	if state == nil then
		return ""
	end
	return state:get_provider_name() or "unknown"
end

-- Chat shows this itself now, in its winbar via chat_header above. The other
-- Agentic* panels have no dynamic header of their own, so this is still where
-- theirs lives.
local function working_component()
	local widget = agentic_widget(vim.api.nvim_get_current_buf())
	local state = widget and widget.session_state
	return (state and working[state]) and "working…" or ""
end

-- Indirection needed because lualine creates component highlights before the
-- per-mode section ones, and `:hi link` to a group that doesn't exist yet fails
-- silently. nvim_set_hl does allow a forward link. Re-applied on ColorScheme
-- because a colorscheme load clears user highlights.
local function set_agentic_highlights()
	-- Fixed to command mode's colors (not the current mode's) as a permanent AI badge
	vim.api.nvim_set_hl(0, "AgenticModel", { link = "lualine_a_command" })
	vim.api.nvim_set_hl(0, "AgenticContextWarn", { link = "DiagnosticWarn" })

	-- The chat winbar is agentic.nvim's own AgenticTitle background (set in its
	-- theme.lua), not a neutral WinBar strip. A plain `link` to a Diagnostic*
	-- group leaves bg unset, which does NOT fall through to whichever group was
	-- active before it in the statusline string -- it falls back to WinBar's
	-- own background, which is a different color. That showed up as a
	-- mismatched patch rather than colored text on the same bar. Pulling
	-- AgenticTitle's actual bg here (instead of hardcoding its hex) keeps this
	-- in sync if agentic.nvim ever changes its theme.
	local title_bg = vim.api.nvim_get_hl(0, { name = "AgenticTitle" }).bg
	local function fg_on_title_bg(diagnostic_group)
		return { fg = vim.api.nvim_get_hl(0, { name = diagnostic_group, link = false }).fg, bg = title_bg }
	end
	vim.api.nvim_set_hl(0, "AgenticUsage", fg_on_title_bg("DiagnosticHint"))
	vim.api.nvim_set_hl(0, "AgenticUsageWarn", fg_on_title_bg("DiagnosticWarn"))
	vim.api.nvim_set_hl(0, "AgenticContext", fg_on_title_bg("DiagnosticInfo"))
	vim.api.nvim_set_hl(0, "AgenticWorking", fg_on_title_bg("DiagnosticWarn"))
end
set_agentic_highlights()
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("AgenticHighlights", { clear = true }),
	callback = set_agentic_highlights,
})

-- Spelled out in full because an extension's `sections` replaces the
-- statusline wholesale. Branch and blame are dropped on purpose: these
-- buffers aren't files under version control. The provider takes filename's
-- usual lualine_c slot (and its plain, no-color styling) since it's the
-- closest thing these buffers have to one. `lualine_x` varies per caller:
-- AgenticChat leaves the working chip out, since chat_header already shows
-- it in that window's winbar.
local function agentic_sections(lualine_x)
	return {
		lualine_a = { { model_component, color = "AgenticModel" }, "mode" },
		lualine_c = { provider_component },
		lualine_x = lualine_x,
		lualine_y = { "progress" },
		lualine_z = { "location" },
	}
end

local lualine = require("lualine")
-- plugins/ui already ran setup(); a second call only replaces the keys it passes,
-- so append to the extension list rather than restating the whole config here
lualine.setup({
	extensions = vim.list_extend(lualine.get_config().extensions, {
		{
			filetypes = { "AgenticChat" },
			sections = agentic_sections({ "encoding", "fileformat", "filetype" }),
		},
		{
			filetypes = { "AgenticInput", "AgenticCode", "AgenticFiles", "AgenticDiagnostics", "AgenticTodos" },
			sections = agentic_sections({
				{ working_component, color = "AgenticContextWarn" },
				"encoding",
				"fileformat",
				"filetype",
			}),
		},
	}),
})

require("blink.cmp").setup({
	-- <Tab> accepts the selected item, falling through to snippet_forward when a
	-- snippet is active and to a literal Tab when no menu is open. Selection is
	-- preselected, so the top item is accepted without arrowing to it first.
	keymap = {
		preset = "super-tab",
		-- super-tab drops <C-y>; re-add it since it still works as an accept
		-- key while a snippet is being filled in.
		["<C-y>"] = { "select_and_accept", "fallback" },
	},
	appearance = { nerd_font_variant = "mono" },
	completion = {
		menu = { border = "rounded" },
		documentation = { auto_show = true, window = { border = "rounded" } },
		-- Without show_with_menu the inline preview and the menu's selected row
		-- render the same text at once, two lines apart.
		ghost_text = { enabled = true, show_with_menu = false },
	},

	-- Off by default. Unlike Neovim's native insert-mode <C-S>, which is a
	-- one-shot popup, this tracks the active parameter as the cursor moves
	-- through the argument list. show_on_insert covers returning to a call that
	-- is already half-typed; the built-in trigger only fires right after a `(`.
	signature = {
		enabled = true,
		window = { border = "rounded" },
		trigger = { show_on_insert = true },
	},

	cmdline = {
		keymap = { ["<Tab>"] = { "show", "accept" } },
		completion = { menu = { auto_show = true }, ghost_text = { enabled = true } },
	},

	-- No `snippets.preset`, so Blink uses Neovim 0.11+ built-in `vim.snippet`.
	sources = {
		default = { "lsp", "path", "snippets", "buffer", "emoji" },
		providers = {
			-- Bodies live in ../../snippets/<filetype>.json, keyed by filename.
			-- friendly-snippets isn't installed, so that directory is the only place
			-- they come from.
			snippets = {
				opts = {
					-- Most of sh.json is valid zsh. Nothing maps to `bash`: both a
					-- `.bash` extension and a bash shebang resolve to filetype `sh`.
					extended_filetypes = { zsh = { "sh" } },
				},
			},
			cmdline = {
				min_keyword_length = function(ctx)
					if ctx.mode == "cmdline" and string.find(ctx.line, " ") == nil then
						return 3
					end
					return 0
				end,
			},
			-- Restricted to prose filetypes because most languages use `:` for method
			-- calls and type annotations; <leader>e covers everywhere else.
			emoji = {
				module = "blink-emoji",
				name = "Emoji",
				score_offset = 15,
				opts = {
					insert = true,
					trigger = function()
						return { ":" }
					end,
				},
				should_show_items = function()
					return vim.tbl_contains({ "gitcommit", "markdown", "text" }, vim.o.filetype)
				end,
			},
		},
	},
	fuzzy = { implementation = "prefer_rust_with_warning" },
})

-- Reuses blink-emoji's data table rather than blink.cmp's completion, which only
-- triggers on a literal `:` and resists being summoned programmatically.
vim.keymap.set("n", "<leader>e", function()
	local emoji_by_label = {}
	local labels = {}
	for _, item in ipairs(require("blink-emoji.emojis").get()) do
		table.insert(labels, item.label)
		emoji_by_label[item.label] = item.insertText
	end

	require("fzf-lua").fzf_exec(labels, {
		prompt = "Emoji> ",
		actions = {
			["default"] = function(selected)
				local emoji = emoji_by_label[selected[1]]
				if emoji then
					vim.api.nvim_put({ emoji }, "c", true, true)
				end
			end,
		},
	})
end, { desc = "Insert emoji" })

-- Keep the borders colored across light/dark toggles
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("BlinkBorders", { clear = true }),
	callback = function()
		vim.api.nvim_set_hl(0, "BlinkCmpMenuBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "BlinkCmpDocBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "BlinkCmpSignatureHelpBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "FloatBorder", { link = "Special" })
	end,
})
