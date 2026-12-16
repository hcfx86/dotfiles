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
	"gomod",
	"gosum",
	"gotmpl",
	"gowork",
	"java",
	"json",
	"make",
	"nix",
	"regex",
	"rust",
	"terraform",
	"toml",
	"yaml",
	"zsh",
})

-- pcall: most filetypes have no parser
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("TreesitterStart", { clear = true }),
	callback = function()
		pcall(vim.treesitter.start)
	end,
})

vim.o.foldexpr = vim.treesitter.foldexpr
vim.o.foldmethod = "expr"
local function expand_tabs(text, width)
	-- Virtual text has no tab stops
	return (text:gsub("\t", string.rep(" ", width)))
end

-- A chunk list is the only foldtext with both highlighting and a line count.
-- vim.lsp.foldtext() returns the line itself when the server has no summary.
local function foldtext()
	local buf = vim.api.nvim_get_current_buf()
	local first = vim.v.foldstart
	local line = vim.api.nvim_buf_get_lines(buf, first - 1, first, false)[1] or ""
	local tally = { ("  ⋯ %d lines"):format(vim.v.foldend - first + 1), "Comment" }

	local summary = vim.lsp.foldtext()
	if summary ~= line then
		return { { summary, "Folded" }, tally }
	end

	-- Per-byte capture lookup is fine: only closed folds on screen are evaluated
	local chunks = {}
	local group, text
	for col = 1, #line do
		local captures = vim.treesitter.get_captures(buf, first - 1, col - 1)
		local hl = #captures > 0 and ("@" .. captures[#captures].capture) or "Folded"
		if hl == group then
			text = text .. line:sub(col, col)
		else
			if text then
				table.insert(chunks, { expand_tabs(text, vim.bo[buf].tabstop), group })
			end
			group, text = hl, line:sub(col, col)
		end
	end
	if text then
		table.insert(chunks, { expand_tabs(text, vim.bo[buf].tabstop), group })
	end

	table.insert(chunks, tally)
	return chunks
end

vim.o.foldtext = foldtext

local conform = require("conform")

conform.setup({
	-- Not installed by this config; see the repo README's Dependencies section.
	formatters_by_ft = {
		lua = { "stylua" },
		rust = { "rustfmt" },
		markdown = { "markdownlint-cli2" },
		nix = { "nixfmt" },
		json = { "prettierd", "prettier" },
		yaml = { "yamlfmt" },
		terraform = { "terraform_fmt" },
		["terraform-vars"] = { "terraform_fmt" },
		bash = { "shfmt" },
		zsh = { "shfmt" },
		sh = { "shfmt" },
		python = { "ruff" },
		-- goimports drops unused imports, which would otherwise not compile
		go = { "goimports", "gofumpt" },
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
		timeout_ms = 3000,
	},
})

vim.keymap.set({ "n", "x" }, "<leader>mp", function()
	conform.format({
		lsp_format = "fallback",
		timeout_ms = 5000,
	})
end, { desc = "Format file or range (in visual mode)" })
