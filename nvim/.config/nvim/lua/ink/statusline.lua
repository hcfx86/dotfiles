local M = {}

--- Escapes `%` for statusline, tabline and winbar expressions.
function M.escape(text)
	return (text:gsub("%%", "%%%%"))
end

return M
