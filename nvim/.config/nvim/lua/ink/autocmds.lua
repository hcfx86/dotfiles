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
	callback = function(args)
		-- Scoped to one buffer: bare :checktime stats every loaded buffer, and
		-- CursorHold fires this every 'updatetime' (250ms) of idling.
		if vim.fn.getcmdwintype() == "" then
			vim.cmd.checktime({ args = { tostring(args.buf) } })
		end
	end,
	desc = "Reload the buffer if it changed on disk",
})

vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("TrimWhitespace", { clear = true }),
	callback = function(args)
		-- Two trailing spaces is a hard line break in markdown, so trimming there
		-- silently reflows the rendered document.
		if vim.bo[args.buf].filetype == "markdown" then
			return
		end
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
		if not vim.env.TMUX_PLUGIN_MANAGER_PATH then
			return
		end
		local script = vim.env.TMUX_PLUGIN_MANAGER_PATH .. "/tmux-window-name/scripts/rename_session_windows.py"
		if not vim.uv.fs_stat(script) then
			return
		end
		-- on_exit closes the handle; without it the process stays a zombie for the
		-- rest of the session.
		local handle
		handle = vim.uv.spawn(script, {}, function()
			handle:close()
		end)
	end,
	desc = "Refresh tmux window names when Neovim starts and exits",
})

-- The global width is 4, but these formats are 2-space by convention and their
-- formatters rewrite them that way on save, so typing at 4 only to have the file
-- snap back is noise. An .editorconfig still wins: it applies on BufRead, which
-- runs after FileType.
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("TwoSpaceIndent", { clear = true }),
	pattern = { "yaml", "terraform", "terraform-vars", "json", "toml" },
	callback = function()
		vim.opt_local.shiftwidth = 2
		vim.opt_local.tabstop = 2
		vim.opt_local.softtabstop = 2
	end,
	desc = "Two-space indent for the formats that assume it",
})

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("Spellcheck", { clear = true }),
	pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
	callback = function()
		vim.opt_local.spell = true
	end,
	desc = "Enable spellcheck for defined filetypes",
})
