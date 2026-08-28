-- rose-pine (main) — ported from alacritty/colors/rose-pine.toml
return {
	foreground = "#e0def4",
	background = "#191724",

	-- Upstream rose-pine uses highlight_high (#524f67) here, which is barely
	-- distinguishable from base. Use text/base instead so the cursor is legible.
	cursor_bg = "#e0def4",
	cursor_fg = "#191724",
	cursor_border = "#e0def4",

	selection_fg = "#e0def4",
	selection_bg = "#403d52",

	ansi = {
		"#26233a", -- black
		"#eb6f92", -- red
		"#31748f", -- green
		"#f6c177", -- yellow
		"#9ccfd8", -- blue
		"#c4a7e7", -- magenta
		"#ebbcba", -- cyan
		"#e0def4", -- white
	},
	brights = {
		"#6e6a86", -- black
		"#eb6f92", -- red
		"#31748f", -- green
		"#f6c177", -- yellow
		"#9ccfd8", -- blue
		"#c4a7e7", -- magenta
		"#ebbcba", -- cyan
		"#e0def4", -- white
	},
}
