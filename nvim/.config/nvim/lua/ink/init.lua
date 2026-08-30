require("config.remap")
require("config.tabline")
require("config.lsp")

vim.opt.ignorecase = true
vim.opt.smartcase = true

vim.wo.number = true
vim.opt.relativenumber = true
vim.wo.signcolumn = "yes"

vim.opt.swapfile = false
vim.opt.undofile = true
vim.opt.writebackup = false

vim.opt.mouse = "a"
vim.opt.clipboard = "unnamedplus"

vim.o.linebreak = true
vim.o.showbreak = "↪ "
vim.opt.scrolloff = 4
vim.opt.sidescrolloff = 8
vim.opt.numberwidth = 2
vim.opt.shiftwidth = 4
vim.opt.tabstop = 4
vim.opt.softtabstop = 4
vim.opt.expandtab = true
vim.opt.breakindent = true
vim.opt.smartindent = true
vim.opt.whichwrap = "bs<>[]hl" -- allow these keys to move across line boundaries

vim.opt.updatetime = 250
vim.opt.timeoutlen = 300

vim.o.completeopt = "menuone,noinsert,popup,fuzzy"
-- Replicate blthe user's cmdline configuration
vim.opt.wildmode = "longest:full,full"
vim.opt.wildoptions = { "pum", "fuzzy" }

vim.opt.cursorline = true
vim.opt.termguicolors = true

vim.opt.splitbelow = true
vim.opt.splitright = true

vim.opt.pumheight = 10

vim.opt.shortmess:append("c") -- suppress ins-completion-menu messages
vim.opt.iskeyword:append("-") -- treat hyphenated words as one word in searches
-- Don't auto-insert the comment leader when wrapping, <Enter>, or 'o'/'O'.
vim.opt.formatoptions:remove({ "c", "r", "o" })
vim.opt.runtimepath:remove("/usr/share/vim/vimfiles") -- keep vim plugins separate in case vim is still used

vim.opt.foldenable = true
vim.opt.foldlevel = 99
vim.opt.fillchars:append({ fold = ">" })

-- vim.o.autocomplete = true -- Enables the overall completion feature.

-- Auto-reload buffers when files change on disk (e.g. from external tools or AI agents)
vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
	callback = function()
		if vim.fn.getcmdwintype() == "" then
			vim.cmd("checktime")
		end
	end,
})

-- remove trailing whitespace (keeppatterns avoids adding to search history)
vim.api.nvim_create_autocmd({ "BufWritePre" }, {
	pattern = { "*" },
	callback = function()
		local save_cursor = vim.fn.getpos(".")
		pcall(function()
			vim.cmd([[keeppatterns %s/\s\+$//e]])
		end)
		vim.fn.setpos(".", save_cursor)
	end,
})

vim.keymap.set("n", "<leader>w", function()
	vim.opt.wrap = not vim.opt.wrap:get()
end, { desc = "Toggle line wrapping" })

local uv = vim.uv

vim.api.nvim_create_autocmd({ "VimEnter", "VimLeave" }, {
	callback = function()
		if vim.env.TMUX_PLUGIN_MANAGER_PATH then
			uv.spawn(vim.env.TMUX_PLUGIN_MANAGER_PATH .. "/tmux-window-name/scripts/rename_session_windows.py", {})
		end
	end,
})

local spell_types = { "text", "plaintex", "typst", "gitcommit", "markdown" }

-- gotmpl filetypes for blueprint repos; *.ext.tmpl uses the filetype of ext
-- (e.g. foo.json.tmpl -> json, bar.sh.tmpl -> bash)
vim.filetype.add({
	extension = {
		gotmpl = "gotmpl",
	},
	pattern = {
		[".*/recipes/.*%.ya?ml"] = "gotmpl",
		[".*%.tmpl$"] = function(path)
			local name = vim.fn.fnamemodify(path, ":t")
			local base = name:match("^(.+)%.tmpl$")
			if base then
				local ext = base:match("%.(%w+)$")
				if ext then
					if ext == "sh" then
						return "bash"
					end
					return ext
				end
			end
			return nil
		end,
	},
})

vim.opt.spell = false

vim.api.nvim_create_augroup("Spellcheck", { clear = true })

vim.api.nvim_create_autocmd({ "FileType" }, {
	group = "Spellcheck",
	pattern = spell_types,
	callback = function()
		vim.opt_local.spell = true
	end,
	desc = "Enable spellcheck for defined filetypes",
})
