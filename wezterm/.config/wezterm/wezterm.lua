local wezterm = require("wezterm")

local config = wezterm.config_builder()

-- Ships its own terminfo (present on this system as `wezterm`), same as
-- Alacritty's default TERM=alacritty. Keeps the tmux.conf terminal-features
-- pattern matching working the same way for both terminals.
config.term = "wezterm"

config.window_decorations = "TITLE|RESIZE"

config.font = wezterm.font("JetBrainsMono Nerd Font")
config.font_size = 13.0

-- Tabs/panes are managed by tmux, not WezTerm.
config.enable_tab_bar = false

-- Mirrors tmux's @rose_pine_variant. Flipped by scripts/infra/rose_pine_switch;
-- WezTerm live-reloads on save, so no restart is needed.
local rose_pine_variant = "main" -- Options are 'main' or 'dawn'

local rose_pine_palettes = {
	main = require("colors.rose-pine"),
	dawn = require("colors.rose-pine-dawn"),
}
config.colors = rose_pine_palettes[rose_pine_variant]

config.keys = {
	{ key = "V", mods = "CTRL|SHIFT", action = wezterm.action.PasteFrom("Clipboard") },

	-- WezTerm's default keytable binds these to its own ActivatePaneDirection,
	-- eating the keypress before it reaches the pty. Disabling the default
	-- assignment lets the raw escape sequence through to tmux, which owns
	-- pane/window navigation (see tmux/.tmux.conf's C-S-Arrow binds).
	{ key = "LeftArrow", mods = "CTRL|SHIFT", action = wezterm.action.DisableDefaultAssignment },
	{ key = "RightArrow", mods = "CTRL|SHIFT", action = wezterm.action.DisableDefaultAssignment },
	{ key = "UpArrow", mods = "CTRL|SHIFT", action = wezterm.action.DisableDefaultAssignment },
	{ key = "DownArrow", mods = "CTRL|SHIFT", action = wezterm.action.DisableDefaultAssignment },
}

return config
