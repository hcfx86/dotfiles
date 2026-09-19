vim.pack.add({
	{ src = "https://github.com/carlos-algms/agentic.nvim" },
	{
		src = "https://github.com/saghen/blink.cmp",
		version = vim.version.range("^1"),
	},
	{ src = "https://github.com/moyiz/blink-emoji.nvim" },
})

-- Chat interface over ACP. This config is shared across workstations that allow
-- different agents, so pick whichever bridge is actually on PATH, in order:
--   claude-agent-acp -- npm i -g @agentclientprotocol/claude-agent-acp
--   kiro-cli         -- curl -fsSL https://cli.kiro.dev/install | bash
-- Neither takes an API key; auth is inherited from that agent's own CLI login
-- (`claude /login` / `kiro-cli login`).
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

require("agentic").setup({
	provider = detect_provider(),
	-- only offer the bridges that are installed, not all thirteen
	provider_switcher = { hide_unhealthy_providers = true },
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

-- Reaches the sessions the provider persisted for this cwd, which is what
-- survives a restart; the plugin's own `\l` only lists sessions live in this
-- instance. Needs ACP `session/list`, which kiro-cli does not advertise as of
-- 2.22.1 -- there it warns, and an id from `kiro-cli chat --list-sessions` has to
-- go to `restore_session_by_id()` instead.
vim.keymap.set("n", "<leader>cr", function()
	require("agentic").restore_session()
end, { desc = "Restore a previous Agentic session" })

-- agentic.nvim renders `provider - model - mode` in its own winbar, but bails out
-- as soon as it finds a non-empty winbar (user/tabline.lua sets a global one), so
-- model and agent mode are never visible. Show them on lualine's statusline for
-- those panels instead. All of a widget's buffers -- chat, prompt, context lists --
-- resolve to the same widget, hence the same session, so every panel agrees.
local function session_state()
	local ok, registry = pcall(require, "agentic.ui.widget_registry")
	if not ok then
		return nil
	end
	local widget = registry.get(vim.api.nvim_get_current_buf())
	return widget and widget.session_state
end

local function model_component()
	local state = session_state()
	if state == nil then
		return ""
	end
	-- nil while the session is still starting up, or for an unlisted model id
	return state:get_model_name() or "unknown"
end

local function mode_component()
	local state = session_state()
	-- unlike the model, an absent mode gets no placeholder: providers that don't
	-- expose modes never report one, and "unknown" there would be noise
	local mode = state and state:get_mode_name()
	return mode and "mode: " .. mode or ""
end

-- Same look as the mode indicator in COMMAND mode. Can't link the component
-- straight to lualine_a_command: lualine creates component highlights before the
-- per-mode section ones, and `:hi link` to a group that doesn't exist yet fails
-- silently. nvim_set_hl does allow a forward link, so go through a group of our
-- own; it keeps following the theme when lualine redefines lualine_a_command on a
-- light/dark toggle.
vim.api.nvim_set_hl(0, "AgenticModel", { link = "lualine_a_command" })

local lualine = require("lualine")
-- plugins/ui already ran setup(); a second call only replaces the keys it passes,
-- so append to the extension list rather than restating the whole config here
lualine.setup({
	extensions = vim.list_extend(lualine.get_config().extensions, {
		{
			filetypes = {
				"AgenticChat",
				"AgenticInput",
				"AgenticCode",
				"AgenticFiles",
				"AgenticDiagnostics",
				"AgenticTodos",
			},
			-- Every section is spelled out because an extension's `sections` replaces
			-- the statusline wholesale rather than merging with the defaults. Git
			-- branch, filename and blame text are deliberately absent: these buffers
			-- aren't files under version control. x/y/z match lualine's defaults.
			sections = {
				lualine_a = { { model_component, color = "AgenticModel" }, "mode" },
				lualine_c = { mode_component },
				lualine_x = { "encoding", "fileformat", "filetype" },
				lualine_y = { "progress" },
				lualine_z = { "location" },
			},
		},
	}),
})

local blink = require("blink.cmp")

blink.setup({
	keymap = { preset = "default" },
	appearance = { nerd_font_variant = "mono" },
	completion = {
		menu = { border = "rounded" },
		documentation = { auto_show = true, window = { border = "rounded" } },
		ghost_text = { enabled = true },
	},

	cmdline = {
		keymap = { ["<Tab>"] = { "show", "accept" } },
		completion = { menu = { auto_show = true }, ghost_text = { enabled = true } },
	},

	-- No `snippets.preset`, so Blink uses Neovim 0.11+ built-in `vim.snippet`.
	sources = {
		default = { "lsp", "path", "snippets", "buffer", "emoji" },
		providers = {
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

-- Reuses blink-emoji's data table instead of driving blink.cmp's Insert-mode
-- completion, which only triggers on an actual `:` in the buffer and fights any
-- attempt to summon it programmatically.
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
	pattern = "*",
	callback = function()
		vim.api.nvim_set_hl(0, "BlinkCmpMenuBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "BlinkCmpDocBorder", { link = "Special" })
		vim.api.nvim_set_hl(0, "FloatBorder", { link = "Special" })
	end,
})

-- Deep-merged into the capabilities user/lsp.lua already set for `*`.
-- vim.lsp.completion.enable() stays off: Blink owns the completion UI.
vim.lsp.config("*", {
	capabilities = blink.get_lsp_capabilities(nil, true),
})
