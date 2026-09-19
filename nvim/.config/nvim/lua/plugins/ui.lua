-- Neovim 0.12's experimental cmdline/message UI, still behind a private module.
-- pcall so a rename on upgrade doesn't take the rest of this file (colorscheme,
-- cursor, gitsigns, lualine) down with it.
pcall(function()
	require("vim._core.ui2").enable({ enable = true })
end)

vim.o.cmdheight = 2

vim.pack.add({
	{ src = "https://github.com/rose-pine/neovim" },
	{ src = "https://github.com/brenoprata10/nvim-highlight-colors" },
	{ src = "https://github.com/nvim-tree/nvim-web-devicons" },
	{ src = "https://github.com/nvim-lualine/lualine.nvim" },
	{ src = "https://github.com/lukas-reineke/indent-blankline.nvim" },
	{ src = "https://github.com/lewis6991/gitsigns.nvim" },
	{ src = "https://github.com/f-person/git-blame.nvim" },
})

-- Sync background with tmux rose-pine variant. vim.system, not vim.fn.system, to
-- keep a shell off the startup path.
vim.o.background = "dark"
if vim.env.TMUX then
	local probe = vim.system({ "tmux", "show-option", "-gqv", "@rose_pine_variant" }, { text = true }):wait()
	if vim.trim(probe.stdout or "") == "dawn" then
		vim.o.background = "light"
	end
end

vim.cmd.colorscheme("rose-pine")

-- Without a highlight group per mode the cursor inherits the terminal's colour
-- and the thin insert bar gets lost between characters.
vim.opt.guicursor = {
	"n-v-c-sm:block-Cursor",
	"i-ci-ve:ver25-CursorInsert-blinkwait300-blinkon500-blinkoff400",
	"r-cr-o:hor20-CursorReplace",
}

local function set_cursor_highlights()
	local palette = require("rose-pine.palette")
	vim.api.nvim_set_hl(0, "Cursor", { fg = palette.base, bg = palette.text })
	vim.api.nvim_set_hl(0, "CursorInsert", { fg = palette.base, bg = palette.rose })
	vim.api.nvim_set_hl(0, "CursorReplace", { fg = palette.base, bg = palette.love })
end

-- On ColorScheme so the colours follow the light/dark toggle below.
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("CursorHighlights", { clear = true }),
	pattern = "rose-pine",
	callback = set_cursor_highlights,
	desc = "Keep the cursor legible against the background in every mode",
})
set_cursor_highlights()

vim.keymap.set("n", "<leader>tt", function()
	vim.o.background = vim.o.background == "dark" and "light" or "dark"
end, { desc = "Alternate between light and dark mode" })

require("nvim-highlight-colors").setup()

require("ibl").setup()

local signs = {
	add = { text = "+" },
	change = { text = "~" },
	delete = { text = "_" },
	topdelete = { text = "‾" },
	changedelete = { text = "~" },
}

require("gitsigns").setup({
	signs = signs,
	signs_staged = vim.deepcopy(signs),
})

vim.keymap.set("n", "<leader>gk", "<cmd>GitBlameToggle<cr>", { desc = "Toggle git-blame" })
vim.g.gitblame_display_virtual_text = false -- shown on the statusline instead
vim.g.gitblame_delay = 50 -- milliseconds
local git_blame = require("gitblame")

require("lualine").setup({
	options = {
		section_separators = "",
		component_separators = "",
		theme = "rose-pine",
	},
	-- plugins/ai adds its own extension for the agentic panels
	extensions = { "fugitive" },
	sections = {
		lualine_c = {
			{ "filename" },
			{ git_blame.get_current_blame_text, cond = git_blame.is_blame_text_available },
		},
	},
})
