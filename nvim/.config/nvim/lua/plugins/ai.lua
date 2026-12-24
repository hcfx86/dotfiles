vim.pack.add({
	{ src = "https://github.com/carlos-algms/agentic.nvim" },
	{
		src = "https://github.com/saghen/blink.cmp",
		version = vim.version.range("^1"),
	},
	{ src = "https://github.com/moyiz/blink-emoji.nvim" },
})

local agentic = require("agentic")
local statusline = require("config.statusline")

-- The windows agentic.nvim opens. Chat and input render their own winbar (see
-- chat_header); the side panels get none. Reused by the lualine extensions at
-- the bottom of this file.
local AGENTIC_CHAT = "AgenticChat"
local AGENTIC_INPUT = "AgenticInput"
local AGENTIC_PANELS = { "AgenticCode", "AgenticFiles", "AgenticDiagnostics", "AgenticTodos" }

local winbar = require("config.winbar")
winbar.plugin_owned[AGENTIC_CHAT] = true
winbar.plugin_owned[AGENTIC_INPUT] = true
for _, filetype in ipairs(AGENTIC_PANELS) do
	winbar.hidden[filetype] = true
end

-- The first bridge on PATH wins. The work Mac has both (claude-agent-acp is in
-- home/common.nix) and must use Kiro.
local acp_bridges = {
	{ provider = "claude-agent-acp", command = "claude-agent-acp" },
	{ provider = "kiro-acp", command = "kiro-cli" },
}
if vim.fn.has("mac") == 1 then
	acp_bridges[1], acp_bridges[2] = acp_bridges[2], acp_bridges[1]
end

local function detect_provider()
	for _, bridge in ipairs(acp_bridges) do
		if vim.fn.executable(bridge.command) == 1 then
			return bridge.provider
		end
	end
	-- none installed: agentic shows its own "not installed" warning on first use
	return acp_bridges[1].provider
end

-- No shape-aware position option upstream, so track it ourselves; an on-screen
-- session needs an explicit rotate_layout (same-value pair dodges its warning).
local last_position = nil

local function preferred_position()
	-- Cells are ~2x taller than wide, so columns > lines*2 means a wide window
	return (vim.o.columns > vim.o.lines * 2) and "right" or "bottom"
end

local function sync_agentic_layout()
	local desired = preferred_position()
	if desired == last_position then
		return
	end
	last_position = desired

	require("agentic.config").windows.position = desired

	local session = require("agentic.session_registry").visible_here()
	if session then
		session.widget:rotate_layout({ desired, desired })
	end
end

sync_agentic_layout()

vim.api.nvim_create_autocmd("VimResized", {
	group = vim.api.nvim_create_augroup("AgenticLayout", { clear = true }),
	callback = sync_agentic_layout,
	desc = "Follow the terminal shape when it changes",
})

-- FocusLost/FocusGained need terminal focus reporting (Ghostty sends it;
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

-- Keyed by session_state identity so both chat_header and the lualine component
-- can check it; the busy hooks are the only public "agent is working" signal.
local working = {}

-- Hooks only carry session_key, so resolve the matching session_state through
-- the registry once here rather than threading it through every hook site.
local function session_state_for_key(session_key)
	local session = require("agentic.session_registry").get(session_key)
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

local LIMIT_ORDER = {
	{ key = "five_hour", label = "5h" },
	{ key = "seven_day", label = "7d" },
	{ key = "seven_day_opus", label = "7d opus" },
	{ key = "seven_day_sonnet", label = "7d sonnet" },
}

-- Upstream leaves units unspecified: treat utilization as a fraction when <= 1,
-- and resetsAt as unix seconds unless large enough to be milliseconds.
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
					-- ↻ is ambiguous-width; some terminals draw it a cell wider than
					-- Neovim expects, so the space keeps the next digit off it.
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

-- Fed through agentic's `headers.chat` hook, not written to `winbar` directly:
-- window_decoration caches its ownership check, so an independent writer races
-- it and flickers. config/winbar.lua leaves these two windows alone for this reason.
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
		table.insert(parts, "effort: " .. statusline.escape(thought))
	end
	local mode = session_state:get_mode_name()
	if mode then
		table.insert(parts, "mode: " .. statusline.escape(mode))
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

	-- `%<` marks the rate-limit and context chips never-truncate; without it
	-- Vim's truncate-from-the-start cuts into whichever chip is widest.
	return format_rate_limits() .. context_chip .. "%< " .. table.concat(parts, "  ")
end

agentic.setup({
	provider = detect_provider(),
	-- Not a default bridge: offered in the provider switcher where installed
	-- (workstation, home/hermes.nix). Its wrapper can't ask for an MFA code here, so
	-- run `awsume aws-profile` in a terminal first.
	acp_providers = {
		["hermes-acp"] = { name = "Hermes ACP", command = "hermes-acp" },
	},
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
	},
})

vim.keymap.set({ "n", "x" }, "<leader>a", agentic.toggle, { desc = "Toggle Agentic chat" })
vim.keymap.set(
	{ "n", "x" },
	"<leader>ca",
	agentic.add_selection_or_file_to_context,
	{ desc = "Add selection or file to Agentic context" }
)

vim.keymap.set("n", "<leader>cn", agentic.new_session, { desc = "Start a new Agentic session" })

-- Reaches the sessions persisted for this cwd, unlike the plugin's own `\l`,
-- which only lists sessions live in this instance. Needs ACP `session/list`; see
-- the README for the kiro-cli workaround.
vim.keymap.set("n", "<leader>cr", agentic.restore_session, { desc = "Restore a previous Agentic session" })

vim.keymap.set("n", "<leader>cx", agentic.stop_generation, { desc = "Stop Agentic generation" })
vim.keymap.set("n", "<leader>cp", agentic.switch_provider, { desc = "Switch Agentic provider" })
vim.keymap.set("n", "<leader>cs", agentic.select_session, { desc = "Pick a live Agentic session" })

-- <leader>cd/<leader>cl are taken by plugins/linting.lua
vim.keymap.set(
	"n",
	"<leader>ce",
	agentic.add_current_line_diagnostics,
	{ desc = "Add line diagnostics to Agentic context" }
)
vim.keymap.set(
	"n",
	"<leader>cE",
	agentic.add_buffer_diagnostics,
	{ desc = "Add buffer diagnostics to Agentic context" }
)

-- Looked up by bufnr since lualine components only ever get a buffer to key
-- off, not a window.
local function current_session_state()
	local widget = require("agentic.ui.widget_registry").get(vim.api.nvim_get_current_buf())
	return widget and widget.session_state
end

local function model_component()
	local state = current_session_state()
	if state == nil then
		return ""
	end
	-- nil while the session is still starting up, or for an unlisted model id
	local name = state:get_model_name() or "unknown"
	-- agentic.nvim's model list marks its default with this; redundant on a badge
	return (name:gsub("%s*%(recommended%)%s*$", ""))
end

local function provider_component()
	local state = current_session_state()
	return state and (state:get_provider_name() or "unknown") or ""
end

-- Only for the panels without a header of their own; chat_header covers the
-- chat window.
local function working_component()
	local state = current_session_state()
	return (state and working[state]) and "working…" or ""
end

-- Forward-linking via nvim_set_hl: lualine builds component highlights before the
-- per-mode ones, so `:hi link` to a not-yet-defined group fails silently. Redone
-- on ColorScheme since loading a scheme clears user highlights.
local function set_agentic_highlights()
	-- Fixed to command mode's colors (not the current mode's) as a permanent AI badge
	vim.api.nvim_set_hl(0, "AgenticModel", { link = "lualine_a_command" })
	vim.api.nvim_set_hl(0, "AgenticContextWarn", { link = "DiagnosticWarn" })

	-- These chips sit on AgenticTitle's bg; a plain link leaves bg unset and falls
	-- back to WinBar's, a mismatched patch. Read the bg so it tracks their theme.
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
	pattern = "rose-pine",
	callback = set_agentic_highlights,
})

-- Spelled out in full because an extension's `sections` replaces the statusline
-- wholesale. Branch and blame are dropped: these buffers aren't versioned files.
-- The provider takes filename's plain lualine_c slot. `lualine_x` varies per
-- caller: AgenticChat omits the working chip, since chat_header already shows it.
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
			filetypes = { AGENTIC_CHAT },
			sections = agentic_sections({ "encoding", "fileformat", "filetype" }),
		},
		{
			filetypes = vim.list_extend({ AGENTIC_INPUT }, AGENTIC_PANELS),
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
	-- <Tab> accepts the top item (preselected, so no arrowing), else jumps a
	-- snippet stop, else a literal Tab.
	keymap = {
		preset = "super-tab",
		-- super-tab drops <C-y>; re-add it since it still works as an accept
		-- key while a snippet is being filled in.
		["<C-y>"] = { "select_and_accept", "fallback" },
	},
	-- Borders come from 'winborder'
	completion = {
		documentation = { auto_show = true },
		-- Without show_with_menu the inline preview and the menu's selected row
		-- render the same text at once, two lines apart.
		ghost_text = { enabled = true, show_with_menu = false },
	},

	-- Off by default. Unlike native <C-S>, this tracks the active parameter as the
	-- cursor moves; show_on_insert re-shows it on returning to a half-typed call.
	signature = {
		enabled = true,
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
			-- Bodies live in ../../snippets/<filetype>.json; friendly-snippets
			-- isn't installed, so that directory is the only source.
			snippets = {
				opts = {
					-- sh.json is valid zsh. Nothing maps to `bash`: a `.bash`
					-- extension and a bash shebang both resolve to filetype `sh`.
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
			-- Prose filetypes only, since most languages use `:` for calls and type
			-- annotations; <leader>e covers everywhere else.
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
	pattern = "rose-pine",
	callback = function()
		vim.api.nvim_set_hl(0, "BlinkCmpMenuBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "BlinkCmpDocBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "BlinkCmpSignatureHelpBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "FloatBorder", { link = "Special" })
	end,
})
