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

-- Fallbacks only: blink.cmp draws its own menu and never reads 'completeopt'
-- (it just saves and restores it), and owns the cmdline. These shape the native
-- ins-completion modes (<C-x><C-f> and friends) and the native wildmenu, so that
-- anything blink doesn't handle -- or everything, if it's disabled -- behaves the
-- same way.
vim.o.completeopt = "menuone,noinsert,popup,fuzzy"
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

vim.o.foldenable = true
vim.o.foldlevel = 99
vim.opt.fillchars:append({ fold = ">" })

vim.o.spell = false

-- gotmpl for blueprint repos; *.ext.tmpl takes the filetype of ext, so
-- foo.json.tmpl -> json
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
