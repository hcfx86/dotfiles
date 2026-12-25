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
vim.o.whichwrap = "bs<>[]hl" -- allow these keys to move across line boundaries

vim.o.updatetime = 250
vim.o.timeoutlen = 300

-- Fallbacks for native completion and the wildmenu; blink ignores these.
vim.o.completeopt = "menuone,noinsert,popup,fuzzy"
vim.o.wildmode = "longest:full,full"
vim.o.wildoptions = "pum,fuzzy"

vim.o.cursorline = true

vim.o.splitbelow = true
vim.o.splitright = true

vim.o.pumheight = 10

-- Matches fzf-lua's default, so every float looks the same
vim.o.winborder = "rounded"

vim.opt.shortmess:append("c")
vim.opt.iskeyword:append("-")
vim.opt.runtimepath:remove("/usr/share/vim/vimfiles") -- keep Vim's plugins out

vim.o.foldlevel = 99 -- folds available but open on entry
vim.opt.fillchars:append({ fold = ">" })

-- gotmpl for blueprint repos; foo.json.tmpl takes json's filetype
vim.filetype.add({
	extension = {
		gotmpl = "gotmpl",
	},
	pattern = {
		[".*/recipes/.*%.ya?ml"] = "gotmpl",
		-- No trailing `$`: vim.filetype.add anchors patterns itself
		[".*%.tmpl"] = function(path)
			local ext = path:match("%.(%w+)%.tmpl$")
			return ext == "sh" and "bash" or ext
		end,
	},
})
