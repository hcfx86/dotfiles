-- Private module in 0.12; pcall so a rename doesn't break the rest of this file
pcall(function()
	require("vim._core.ui2").enable({ enable = true })
end)

vim.o.cmdheight = 2

vim.pack.add({
	{ src = "https://github.com/rose-pine/neovim" },
	{ src = "https://github.com/brenoprata10/nvim-highlight-colors" },
	{ src = "https://github.com/nvim-lualine/lualine.nvim" },
	{ src = "https://github.com/lukas-reineke/indent-blankline.nvim" },
	{ src = "https://github.com/lewis6991/gitsigns.nvim" },
})

vim.o.background = "dark"

vim.cmd.colorscheme("rose-pine")

-- Per-mode groups: otherwise the thin insert bar gets lost between characters
vim.o.guicursor = {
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

-- On ColorScheme so the colours follow the light/dark toggle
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

local gitsigns = require("gitsigns")

gitsigns.setup({
	signs = signs,
	signs_staged = signs,
	current_line_blame = true,
	current_line_blame_opts = {
		virt_text = false, -- shown on the statusline instead
		delay = 50,
	},
})

vim.keymap.set("n", "<leader>gk", gitsigns.toggle_current_line_blame, { desc = "Toggle git blame" })

-- 0.13 multicursor keeps its cursors as extmarks in this namespace, primary included
local multicursor_ns = vim.api.nvim_create_namespace("nvim.multicursor")
local function cursor_count()
	local count = #vim.api.nvim_buf_get_extmarks(0, multicursor_ns, 0, -1, {})
	return count > 0 and ("%d cursors"):format(count) or ""
end

require("lualine").setup({
	options = {
		section_separators = "",
		component_separators = "",
		theme = "rose-pine",
	},
	sections = {
		lualine_c = {
			{ cursor_count, color = "MCursor" },
			"filename",
			-- populated even with virt_text off
			function()
				return vim.b.gitsigns_blame_line or ""
			end,
		},
	},
})
