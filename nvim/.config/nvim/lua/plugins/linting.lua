vim.pack.add({
	{ src = "https://github.com/mfussenegger/nvim-lint" },
})

local fzf = require("fzf-lua")
local lint = require("lint")

-- Not installed by this config; see the repo README's Dependencies section.
lint.linters_by_ft = {
	lua = { "luacheck" },
	bash = { "shellcheck" },
	sh = { "shellcheck" },
	terraform = { "tflint" },
	markdown = { "markdownlint-cli2" },
	go = { "golangcilint" },
}

-- gopls already reports these live: typecheck is the compiler error again, and
-- gopls runs vet's analyzers. Ceiling: govet tuning in .golangci.yml only shows in CI.
local golangcilint = lint.linters.golangcilint
local parse_golangcilint = golangcilint.parser
golangcilint.parser = function(...)
	return vim.tbl_filter(function(diagnostic)
		return diagnostic.source ~= "typecheck" and diagnostic.source ~= "govet"
	end, parse_golangcilint(...))
end

-- Only installed linters: a missing binary would warn on every buffer.
local function lint_installed()
	local installed = vim.tbl_filter(function(name)
		local cmd = (lint.linters[name] or {}).cmd
		return type(cmd) ~= "string" or vim.fn.executable(cmd) == 1
	end, lint.linters_by_ft[vim.bo.filetype] or {})

	if #installed > 0 then
		lint.try_lint(installed)
	end
end

-- Not BufEnter (every window switch) or InsertLeave (linters read the on-disk file)
vim.api.nvim_create_autocmd({ "FileType", "BufWritePost" }, {
	group = vim.api.nvim_create_augroup("Lint", { clear = true }),
	callback = lint_installed,
	desc = "Lint on load and on save",
})

vim.keymap.set("n", "<leader>l", lint_installed, { desc = "Trigger linting for current file" })

-- Long tflint/golangci-lint messages wrap: virtual_lines' overflow="auto" follows 'wrap'
vim.keymap.set("n", "<leader>d", function()
	local on = not vim.diagnostic.config().virtual_lines
	vim.diagnostic.config({ virtual_lines = on and { current_line = true } })
end, { desc = "Toggle inline diagnostics" })

vim.keymap.set("n", "<leader>cd", function()
	local line = vim.api.nvim_win_get_cursor(0)[1] - 1
	local diagnostics = vim.diagnostic.get(0, { lnum = line })
	if #diagnostics == 0 then
		vim.notify("No diagnostics on current line", vim.log.levels.WARN)
		return
	end

	local messages = vim.tbl_map(function(diagnostic)
		return diagnostic.message
	end, diagnostics)
	vim.fn.setreg("+", table.concat(messages, "\n"))
	vim.notify("Copied diagnostic(s) to clipboard", vim.log.levels.INFO)
end, { desc = "Copy diagnostic to clipboard" })

-- Global, not in LspAttach: nvim-lint produces diagnostics without a server
vim.keymap.set("n", "<leader>cl", fzf.diagnostics_document, { desc = "List diagnostics in file" })
vim.keymap.set("n", "<leader>cL", fzf.diagnostics_workspace, { desc = "List diagnostics in workspace" })
