-- On FileType, not :set: ftplugins would put these flags back.
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("FormatOptions", { clear = true }),
	callback = function()
		vim.opt_local.formatoptions:remove({ "c", "r", "o" })
	end,
	desc = "Don't auto-insert the comment leader when wrapping, on <Enter> or on o/O",
})

vim.api.nvim_create_autocmd({ "FocusGained", "BufEnter", "CursorHold" }, {
	group = vim.api.nvim_create_augroup("Checktime", { clear = true }),
	callback = function(args)
		-- One buffer only: bare :checktime stats every buffer, on every CursorHold
		if vim.fn.getcmdwintype() == "" then
			vim.cmd.checktime({ args = { tostring(args.buf) } })
		end
	end,
	desc = "Reload the buffer if it changed on disk",
})

vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("TrimWhitespace", { clear = true }),
	callback = function(args)
		-- Two trailing spaces are a hard line break in markdown
		if vim.bo[args.buf].filetype == "markdown" then
			return
		end
		-- winsaveview, not just the cursor: :s can scroll the window too
		local view = vim.fn.winsaveview()
		vim.cmd([[keeppatterns %s/\s\+$//e]])
		vim.fn.winrestview(view)
	end,
	desc = "Remove trailing whitespace on save",
})

-- Matches what their formatters rewrite to on save. .editorconfig still wins:
-- it applies on BufRead, after FileType.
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

-- Slugs come from the heading's source text, so a heading containing a
-- [link](url) won't match GitHub's slug for it.
local function goto_markdown_anchor(anchor)
	local ok, parser = pcall(vim.treesitter.get_parser, 0, "markdown")
	if not ok or not parser then
		return false
	end
	local query = vim.treesitter.query.parse(
		"markdown",
		"[(atx_heading heading_content: (_) @h) (setext_heading heading_content: (_) @h)]"
	)
	local seen = {} -- GitHub numbers repeats: foo, foo-1, foo-2
	for _, node in query:iter_captures(parser:parse()[1]:root(), 0) do
		-- %p is ASCII-only, so accented letters survive, as they do on GitHub
		local slug = vim.fn
			.tolower(vim.trim(vim.treesitter.get_node_text(node, 0)))
			:gsub("%p", function(c)
				return (c == "-" or c == "_") and c or ""
			end)
			:gsub(" ", "-")
		local count = seen[slug] or 0
		seen[slug] = count + 1
		if count > 0 then
			slug = slug .. "-" .. count
		end
		if slug == anchor then
			vim.cmd.normal({ "m'", bang = true }) -- so <C-o> comes back
			vim.api.nvim_win_set_cursor(0, { node:start() + 1, 0 })
			return true
		end
	end
	return false
end

-- No render plugin: the bundled tree-sitter queries already conceal markup.
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("Markdown", { clear = true }),
	pattern = "markdown",
	callback = function(args)
		vim.wo.conceallevel = 2

		vim.keymap.set("n", "<leader>tm", function()
			vim.wo.conceallevel = vim.wo.conceallevel == 0 and 2 or 0
		end, { buffer = args.buf, desc = "Toggle markdown rendering (conceal)" })

		-- The default gx sends file links to the OS, resolved against cwd. _get_urls
		-- is private, but the default gx calls it too, so a rename breaks both.
		vim.keymap.set("n", "gx", function()
			for _, url in ipairs(vim.ui._get_urls()) do
				if url:match("^%a[%w+.-]*:") then
					vim.ui.open(url)
				else
					local path, anchor = url:match("^([^#]*)#?(.*)$")
					path = vim.uri_decode(path)
					if path ~= "" then -- empty: a #section in this same file
						path = vim.fs.normalize(path)
						if not vim.startswith(path, "/") then
							path = vim.fs.joinpath(vim.fs.dirname(vim.api.nvim_buf_get_name(args.buf)), path)
						end
						if not vim.uv.fs_stat(path) then
							vim.notify("No such file: " .. path, vim.log.levels.WARN)
							return
						end
						vim.cmd.edit(vim.fn.fnameescape(path)) -- directories open in Oil
					end
					if anchor ~= "" and vim.bo.filetype == "markdown" then
						anchor = vim.fn.tolower(vim.uri_decode(anchor))
						if not goto_markdown_anchor(anchor) then
							vim.notify("No heading for #" .. anchor, vim.log.levels.WARN)
						end
					end
				end
			end
		end, { buffer = args.buf, desc = "Follow link (URL in browser, file in a buffer)" })
	end,
	desc = "Markdown conceal toggle and link following",
})
