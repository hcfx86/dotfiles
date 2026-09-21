local root = require("config.root")
local statusline = require("config.statusline")

-- The marker borrows Error's foreground, but needs the background of whichever
-- segment it sits on or it renders as a mismatched patch.
local function set_tabline_highlights()
	-- link = false resolves WildMenu -> IncSearch -> CurSearch to real colors
	-- rather than returning an unresolved { link = ... } table.
	local tabline_bg = vim.api.nvim_get_hl(0, { name = "TabLine", link = false }).bg
	local wildmenu_bg = vim.api.nvim_get_hl(0, { name = "WildMenu", link = false }).bg
	local error_fg = vim.api.nvim_get_hl(0, { name = "Error", link = false }).fg
	vim.api.nvim_set_hl(0, "TabLineModified", { fg = error_fg, bg = tabline_bg })
	vim.api.nvim_set_hl(0, "TabLineSelModified", { fg = error_fg, bg = wildmenu_bg })
end

vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("TabLineHighlights", { clear = true }),
	pattern = "rose-pine",
	callback = set_tabline_highlights,
	desc = "Keep the tabline modified marker's background matching its segment",
})
set_tabline_highlights()

local function git_relative_path(abs_path)
	if abs_path == "" then
		return "[No Name]"
	end
	local git_root = root.git(abs_path)
	return git_root and vim.fs.relpath(git_root, abs_path) or abs_path
end

function _G.InkTabLine()
	local current_buf = vim.api.nvim_get_current_buf()
	local available_width = vim.o.columns
	local used_width = 0
	local tabline = ""
	local ellipsis = "%#TabLineFill# ..."

	local valid_bufs = {}

	-- Current buffer first so it is never the one the width cap below drops
	if vim.bo[current_buf].buflisted then
		table.insert(valid_bufs, current_buf)
	end

	-- the rest in native ID order, which is the order :bnext walks
	for _, bufnr in ipairs(vim.api.nvim_list_bufs()) do
		if bufnr ~= current_buf and vim.bo[bufnr].buflisted then
			table.insert(valid_bufs, bufnr)
		end
	end

	for _, bufnr in ipairs(valid_bufs) do
		local is_current = (bufnr == current_buf)
		local name = git_relative_path(vim.api.nvim_buf_get_name(bufnr))

		local hl = is_current and "%#WildMenu#" or "%#TabLine#"
		local status_group = is_current and "%#TabLineSelModified#" or "%#TabLineModified#"

		local markers = (vim.bo[bufnr].modified and "● " or "") .. (vim.bo[bufnr].readonly and " " or "")
		local marker_segment = markers ~= "" and status_group .. markers .. hl or ""

		local display_width = vim.api.nvim_strwidth(string.format(" %s %s", name, markers))
		if used_width + display_width > available_width - 4 then
			tabline = tabline .. ellipsis
			break
		end

		-- Escaped only here, so the width above is measured on what's displayed
		local escaped = statusline.escape(name)
		tabline = tabline .. string.format("%s %s %s", hl, escaped, marker_segment)
		used_width = used_width + display_width
	end

	return tabline .. "%#TabLineFill#"
end

vim.o.tabline = "%!v:lua.InkTabLine()"
vim.o.showtabline = 2
