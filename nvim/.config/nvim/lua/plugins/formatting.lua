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
local function expand_tabs(text, width)
	-- Extra parens: gsub also returns a count, and these go straight into a
	-- chunk table. Virtual text has no tab stops to align against.
	return (text:gsub("\t", string.rep(" ", width)))
end

-- Returning a list draws the fold line as overlay virtual text (0.10+), which is
-- the only way to get highlighting and a line count at once: `foldtext = ""`
-- renders the real line but can't append anything, and the builtin foldtext()
-- counts the lines but flattens everything to `Folded` and drops indentation.
--
-- vim.lsp.foldtext() hands back the server's collapsedText where there is one
-- and getline() where there isn't, so comparing it against the buffer line is
-- what distinguishes a real summary from that fallback. Calling it with no
-- server attached is safe -- it takes the same getline path.
local function foldtext()
	local buf = vim.api.nvim_get_current_buf()
	local first = vim.v.foldstart
	local line = vim.api.nvim_buf_get_lines(buf, first - 1, first, false)[1] or ""
	local tally = { ("  ⋯ %d lines"):format(vim.v.foldend - first + 1), "Comment" }

	local summary = vim.lsp.foldtext()
	if summary ~= line then
		return { { summary, "Folded" }, tally }
	end

	-- One capture lookup per byte, merging the runs that share one. Only folds
	-- currently closed and on screen are ever evaluated, so the cost is per
	-- redraw of a handful of lines.
	local chunks = {}
	local group, text
	for col = 1, #line do
		local captures = vim.treesitter.get_captures_at_pos(buf, first - 1, col - 1)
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

_G.FoldText = foldtext
vim.o.foldtext = "v:lua.FoldText()"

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
