require("config.remap")
require("config.tabline")
require("config.lsp")

vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.number = true
vim.o.relativenumber = true
vim.o.signcolumn = "yes"

vim.o.swapfile = false
vim.o.undofile = true
vim.o.writebackup = false

vim.o.mouse = "a"
vim.o.clipboard = "unnamedplus"

vim.o.linebreak = true
vim.o.showbreak = "↪ "
vim.o.scrolloff = 4
vim.o.sidescrolloff = 8
vim.o.numberwidth = 2
vim.o.shiftwidth = 4
vim.o.tabstop = 4
vim.o.softtabstop = 4
vim.o.expandtab = true
vim.o.breakindent = true
vim.o.smartindent = true
vim.o.whichwrap = "bs<>[]hl" -- allow these keys to move across line boundaries

vim.o.updatetime = 250
vim.o.timeoutlen = 300

vim.o.completeopt = "menuone,noinsert,popup,fuzzy"
-- Replicate blthe user's cmdline configuration
vim.o.wildmode = "longest:full,full"
vim.opt.wildoptions = { "pum", "fuzzy" }

vim.o.cursorline = true
vim.o.termguicolors = true

vim.o.splitbelow = true
vim.o.splitright = true

vim.o.pumheight = 10

vim.opt.shortmess:append("c") -- suppress ins-completion-menu messages
vim.opt.iskeyword:append("-") -- treat hyphenated words as one word in searches
vim.opt.runtimepath:remove("/usr/share/vim/vimfiles") -- keep vim plugins separate in case vim is still used

-- In a FileType autocmd, not a plain :set -- ftplugins set 'formatoptions' per
-- buffer and would put these flags back.
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("FormatOptions", { clear = true }),
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
	desc = "Don't auto-insert the comment leader when wrapping, on <Enter> or on o/O",
})

vim.o.foldenable = true
vim.o.foldlevel = 99
vim.opt.fillchars:append({ fold = ">" })

-- Pick up edits made outside Neovim (external tools, AI agents)
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
	callback = function()
		if vim.fn.getcmdwintype() == "" then
			vim.cmd("checktime")
		end
	end,
})

vim.api.nvim_create_autocmd({ "BufWritePre" }, {
	pattern = { "*" },
	callback = function()
		local save_cursor = vim.fn.getpos(".")
		-- keeppatterns: don't push the trailing-space pattern into the search history
		pcall(vim.cmd, [[keeppatterns %s/\s\+$//e]])
		vim.fn.setpos(".", save_cursor)
	end,
	desc = "Remove trailing whitespace on save",
})

vim.keymap.set("n", "<leader>w", function()
	vim.o.wrap = not vim.o.wrap
end, { desc = "Toggle line wrapping" })

vim.api.nvim_create_autocmd({ "VimEnter", "VimLeave" }, {
	callback = function()
		if vim.env.TMUX_PLUGIN_MANAGER_PATH then
			vim.uv.spawn(vim.env.TMUX_PLUGIN_MANAGER_PATH .. "/tmux-window-name/scripts/rename_session_windows.py", {})
		end
	end,
	desc = "Refresh tmux window names when Neovim starts and exits",
})

-- gotmpl filetypes for blueprint repos; *.ext.tmpl takes the filetype of ext
-- (e.g. foo.json.tmpl -> json, bar.sh.tmpl -> bash)
vim.filetype.add({
	extension = {
		gotmpl = "gotmpl",
	},
	pattern = {
		[".*/recipes/.*%.ya?ml"] = "gotmpl",
		-- No trailing `$`: vim.filetype.add anchors patterns itself, and the extra
		-- one made this never match, leaving every *.tmpl as filetype `template`.
		[".*%.tmpl"] = function(path)
			local ext = path:match("%.(%w+)%.tmpl$")
			return ext == "sh" and "bash" or ext
		end,
	},
})

vim.o.spell = false

vim.api.nvim_create_autocmd({ "FileType" }, {
	group = vim.api.nvim_create_augroup("Spellcheck", { clear = true }),
	pattern = { "text", "plaintex", "typst", "gitcommit", "markdown" },
	callback = function()
		vim.opt_local.spell = true
	end,
	desc = "Enable spellcheck for defined filetypes",
})
