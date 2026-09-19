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

-- Reaches the sessions persisted for this cwd, unlike the plugin's own `\l`,
-- which only lists sessions live in this instance. Needs ACP `session/list`; see
-- the README for the kiro-cli workaround.
vim.keymap.set("n", "<leader>cr", function()
	require("agentic").restore_session()
end, { desc = "Restore a previous Agentic session" })

-- agentic.nvim renders provider/model/mode in its own winbar, but bails out when
-- it finds a non-empty one -- and user/tabline.lua sets a global winbar. Put them
-- on lualine instead. Every buffer of a widget resolves to the same session, so
-- all its panels agree.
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

-- Indirection needed because lualine creates component highlights before the
-- per-mode section ones, and `:hi link` to a group that doesn't exist yet fails
-- silently. nvim_set_hl does allow a forward link, and this keeps following the
-- theme when lualine redefines lualine_a_command on a light/dark toggle.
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
			-- Spelled out in full because an extension's `sections` replaces the
			-- statusline wholesale. Branch, filename and blame are dropped on
			-- purpose: these buffers aren't files under version control.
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

require("blink.cmp").setup({
	-- <Tab> accepts the selected item, falling through to snippet_forward when a
	-- snippet is active and to a literal Tab when no menu is open. Selection is
	-- preselected, so the top item is accepted without arrowing to it first.
	keymap = {
		preset = "super-tab",
		-- super-tab is the default preset minus <C-y>; keep it, it was the accept
		-- key before, and it still works while a snippet is being filled in.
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
