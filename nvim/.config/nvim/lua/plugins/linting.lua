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

-- virtual_lines doesn't wrap, and tflint/golangci-lint messages run off-screen
local function wrap(message, max_width)
	local lines, current = {}, ""
	for word in message:gmatch("%S+") do
		if current ~= "" and #current + #word + 1 > max_width then
			table.insert(lines, current)
			current = word
		else
			current = current == "" and word or current .. " " .. word
		end
	end
	table.insert(lines, current)
	return table.concat(lines, "\n")
end

vim.keymap.set("n", "<leader>d", function()
	if vim.diagnostic.config().virtual_lines then
		vim.diagnostic.config({ virtual_lines = false })
		return
	end
	vim.diagnostic.config({
		virtual_lines = {
			current_line = true,
			format = function(diagnostic)
				return wrap(diagnostic.message, math.max(vim.api.nvim_win_get_width(0) - 15, 30))
			end,
		},
	})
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
