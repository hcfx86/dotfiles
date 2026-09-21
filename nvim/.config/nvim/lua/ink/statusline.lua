local M = {}

--- Escapes text for a statusline, tabline or winbar expression, where `%`
--- introduces an item. Filenames, directories and agent-supplied strings all
--- reach one.
function M.escape(text)
	return (text:gsub("%%", "%%%%"))
end

return M
