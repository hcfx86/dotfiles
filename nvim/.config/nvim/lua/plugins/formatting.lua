vim.pack.add({
	{ src = "https://github.com/nvim-treesitter/nvim-treesitter", version = "main" },
	{ src = "https://github.com/stevearc/conform.nvim" },
})

require("nvim-treesitter").install({
	"bash",
	"cmake",
	"dockerfile",
	"gitignore",
	"go",
	"gotmpl",
	"java",
	"json",
	"make",
	"regex",
	"rust",
	"terraform",
	"toml",
	"yaml",
})

-- zsh resolves to a `zsh` language that has no parser, so these buffers fell
-- back to regex syntax with no folds. bash's grammar covers the shared subset;
-- zsh-only syntax (glob qualifiers, `${(f)...}`) is what it can't parse.
vim.treesitter.language.register("bash", "zsh")

-- pcall: no parser installed for this filetype is the normal case, not an error
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
	callback = function()
		pcall(vim.treesitter.start)
	end,
})

vim.o.foldexpr = "v:lua.vim.treesitter.foldexpr()"
vim.o.foldmethod = "expr"
-- Empty, not a string to show: 'foldtext' is an expression, so a literal like
-- "> " silently fails to evaluate and falls back to `+-- N lines folded`. Empty
-- renders the fold's first line with its treesitter highlighting instead, which
-- is what pairs with the foldexpr above. `fillchars.fold` sets what pads the
-- rest of the line.
vim.o.foldtext = ""

local conform = require("conform")

conform.setup({
	-- None of these are installed by this config. brew: stylua, markdownlint-cli2,
	-- prettierd, yamlfmt, shfmt, ruff. go install mvdan.cc/gofumpt@latest.
	-- rustfmt and terraform fmt ship with their own toolchains.
	formatters_by_ft = {
		lua = { "stylua" },
		rust = { "rustfmt" },
		markdown = { "markdownlint-cli2" },
		json = { "prettierd", "prettier" },
		yaml = { "yamlfmt" },
		terraform = { "terraform_fmt" },
		["terraform-vars"] = { "terraform_fmt" },
		bash = { "shfmt" },
		zsh = { "shfmt" },
		sh = { "shfmt" },
		python = { "ruff" },
		go = { "gofumpt" },
	},
	formatters = {
		prettier = {
			prepend_args = { "--prose-wrap", "always" },
		},
		shfmt = {
			prepend_args = { "-i", "4", "-ci" },
		},
		ruff = {
			prepend_args = { "--extend-select", "I" },
		},
		yamlfmt = {
			prepend_args = { "-formatter", "max_line_length=0,retain_document_start=true" },
		},
	},
	format_on_save = {
		lsp_format = "fallback",
		async = false,
		timeout_ms = 3000,
	},
})

vim.keymap.set({ "n", "v" }, "<leader>mp", function()
	conform.format({
		lsp_format = "fallback",
		async = false,
		timeout_ms = 5000,
	})
end, { desc = "Format file or range (in visual mode)" })
