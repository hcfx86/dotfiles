local git = require("config.git")

-- The modified/readonly marker borrows Error's foreground but must sit on
-- top of whichever segment background it's drawn over (TabLine vs WildMenu
-- for the current buffer), or the marker shows up as a mismatched patch.
local function set_status_highlights()
	-- link = false to resolve WildMenu -> IncSearch -> CurSearch to real colors
	-- instead of getting back an unresolved { link = ... } table.
	local tabline_bg = vim.api.nvim_get_hl(0, { name = "TabLine", link = false }).bg
	local wildmenu_bg = vim.api.nvim_get_hl(0, { name = "WildMenu", link = false }).bg
	local error_fg = vim.api.nvim_get_hl(0, { name = "Error", link = false }).fg
	vim.api.nvim_set_hl(0, "TabLineModified", { fg = error_fg, bg = tabline_bg })
	vim.api.nvim_set_hl(0, "TabLineSelModified", { fg = error_fg, bg = wildmenu_bg })
end

vim.api.nvim_create_autocmd("ColorScheme", {
	pattern = "rose-pine",
	callback = set_status_highlights,
	desc = "Keep the tabline modified marker's background matching its segment",
})
set_status_highlights()

local function git_relative_path(abs_path)
	if abs_path == "" then
		return "[No Name]"
	end
	local root = git.root(abs_path)
	if root then
		local rel = abs_path:sub(#root + 2) -- strip root + trailing /
		return rel ~= "" and rel or abs_path
	end
	return abs_path
end

function _G.TabLine()
	local current_buf = vim.api.nvim_get_current_buf()
	local available_width = vim.o.columns
	local used_width = 0
	local tabline = ""
	local ellipsis = "%#TabLineFill# ..."

	local valid_bufs = {}

	if vim.bo[current_buf].buflisted then
		table.insert(valid_bufs, current_buf)
	end

	-- native ID order matches :bnext
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if bufnr ~= current_buf and vim.api.nvim_buf_is_valid(bufnr) and vim.bo[bufnr].buflisted then
			table.insert(valid_bufs, bufnr)
		end
	end

	for _, bufnr in ipairs(valid_bufs) do
		local is_current = (bufnr == current_buf)
		local name = git_relative_path(vim.api.nvim_buf_get_name(bufnr))

		local hl = is_current and "%#WildMenu#" or "%#TabLine#"
		local status_group = is_current and "%#TabLineSelModified#" or "%#TabLineModified#"

		local status_raw = ""
		local status_hl = ""
		if vim.bo[bufnr].modified then
			status_raw = status_raw .. "● "
			status_hl = status_hl .. status_group .. "● " .. hl
		end
		if vim.bo[bufnr].readonly then
			status_raw = status_raw .. " "
			status_hl = status_hl .. status_group .. " " .. hl
		end

		local text_to_measure = string.format(" %s %s", name, status_raw)
		local display_width = vim.api.nvim_strwidth(text_to_measure)

		if used_width + display_width > available_width - 4 then
			tabline = tabline .. ellipsis
			break
		end

		local segment = string.format("%s %s %s", hl, name, status_hl)
		tabline = tabline .. segment
		used_width = used_width + display_width
	end

	return tabline .. "%#TabLineFill#"
end

vim.opt.tabline = "%!v:lua.TabLine()"
vim.opt.showtabline = 2 -- always show tabs

-- Adds the buffer name to the top of each window
vim.opt.winbar = " %t %m"
