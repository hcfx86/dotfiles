-- rose-pine-dawn — ported from alacritty/colors/rose-pine-dawn.toml
return {
	foreground = "#575279",
	background = "#faf4ed",

	-- Upstream rose-pine-dawn uses #cecacd here, which is barely
	-- distinguishable from base. Use text/base instead so the cursor is legible.
	cursor_bg = "#575279",
	cursor_fg = "#faf4ed",
	cursor_border = "#575279",

	selection_fg = "#575279",
	selection_bg = "#dfdad9",

	ansi = {
		"#f2e9e1", -- black
		"#b4637a", -- red
		"#286983", -- green
		"#ea9d34", -- yellow
		"#56949f", -- blue
		"#907aa9", -- magenta
		"#d7827e", -- cyan
		"#575279", -- white
	},
	brights = {
		"#9893a5", -- black
		"#b4637a", -- red
		"#286983", -- green
		"#ea9d34", -- yellow
		"#56949f", -- blue
		"#907aa9", -- magenta
		"#d7827e", -- cyan
		"#575279", -- white
	},
}
