-- In a FileType autocmd, not a plain :set -- ftplugins set 'formatoptions' per
-- buffer and would put these flags back.
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("FormatOptions", { clear = true }),
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
	desc = "Don't auto-insert the comment leader when wrapping, on <Enter> or on o/O",
})

-- Pick up edits made outside Neovim (external tools, AI agents)
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
	group = vim.api.nvim_create_augroup("Checktime", { clear = true }),
	callback = function()
		if vim.fn.getcmdwintype() == "" then
			vim.cmd("checktime")
		end
	end,
	desc = "Reload buffers changed on disk",
})

vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("TrimWhitespace", { clear = true }),
	callback = function()
		local save_cursor = vim.fn.getpos(".")
		-- keeppatterns: don't push the trailing-space pattern into the search history
		pcall(vim.cmd, [[keeppatterns %s/\s\+$//e]])
		vim.fn.setpos(".", save_cursor)
	end,
	desc = "Remove trailing whitespace on save",
})

vim.api.nvim_create_autocmd({ "VimEnter", "VimLeave" }, {
	group = vim.api.nvim_create_augroup("TmuxWindowName", { clear = true }),
	callback = function()
		if vim.env.TMUX_PLUGIN_MANAGER_PATH then
			vim.uv.spawn(vim.env.TMUX_PLUGIN_MANAGER_PATH .. "/tmux-window-name/scripts/rename_session_windows.py", {})
		end
	end,
	desc = "Refresh tmux window names when Neovim starts and exits",
})

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("Spellcheck", { clear = true }),
	pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
	callback = function()
		vim.opt_local.spell = true
	end,
	desc = "Enable spellcheck for defined filetypes",
})
