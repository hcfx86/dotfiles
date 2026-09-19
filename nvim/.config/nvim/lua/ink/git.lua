local M = {}

local root_cache = {}

--- Returns the git root containing `path` (file or directory), or nil.
function M.root(path)
	local dir = vim.fn.fnamemodify(path, ":p:h")
	if root_cache[dir] == nil then
		root_cache[dir] = vim.fs.root(dir, ".git") or false
	end
	return root_cache[dir] or nil
end

vim.api.nvim_create_autocmd("DirChanged", {
	group = vim.api.nvim_create_augroup("GitRootCache", { clear = true }),
	callback = function()
		root_cache = {}
	end,
	desc = "Drop the cached git roots when the cwd moves",
})

return M
