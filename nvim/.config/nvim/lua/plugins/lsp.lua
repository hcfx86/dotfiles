local fzf = require("fzf-lua")

-- Capabilities come from blink.cmp's plugin/ file; blink owns completion.

vim.lsp.enable({
	"luals",
	"rust",
	"gopls",
	"bashls",
	"terraform",
	"nixd",
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
	desc = "Buffer-local LSP keymaps and capability-gated features",
	callback = function(args)
		local client = assert(vim.lsp.get_client_by_id(args.data.client_id))
		local bufnr = args.buf

		if client:supports_method("textDocument/inlayHint") then
			vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })

			vim.keymap.set("n", "<leader>th", function()
				local is_enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr })
				vim.lsp.inlay_hint.enable(not is_enabled, { bufnr = bufnr })
			end, { buffer = bufnr, desc = "Toggle Inlay Hints" })
		end

		if client:supports_method("textDocument/foldingRange") then
			-- Window-local so it doesn't follow the window into the next buffer
			vim.wo[0][0].foldexpr = vim.lsp.foldexpr
			vim.wo[0][0].foldmethod = "expr"
			-- foldtext stays global: the custom one adds a line count
		end

		-- Lenses only display where enabled (lsp/gopls.lua); this runs the one on the line
		if client:supports_method("textDocument/codeLens") then
			vim.keymap.set("n", "<leader>cc", vim.lsp.codelens.run, { buffer = bufnr, desc = "Run code lens" })
		end

		if client:supports_method("textDocument/documentSymbol") then
			vim.keymap.set("n", "<leader>ss", fzf.lsp_document_symbols, { buffer = bufnr, desc = "Find symbol" })
		end

		if client:supports_method("workspace/symbol") then
			-- Live: gopls and rust-analyzer cap results, so re-query per keystroke.
			-- cwd_only keeps out ~/.cargo, ~/.rustup and GOPATH/pkg/mod.
			local root = client.root_dir

			vim.keymap.set("n", "<leader>sS", function()
				fzf.lsp_live_workspace_symbols({ cwd = root, cwd_only = root ~= nil })
			end, { buffer = bufnr, desc = "Find symbol in project" })
		end

		vim.keymap.set("n", "gd", fzf.lsp_definitions, { buffer = bufnr, desc = "Go to definition" })
		-- grr, not gr: gr would make Neovim's gr* maps wait out 'timeoutlen'
		vim.keymap.set("n", "grr", fzf.lsp_references, { buffer = bufnr, desc = "Find references" })
		vim.keymap.set("n", "gI", fzf.lsp_implementations, { buffer = bufnr, desc = "Go to implementation" })
		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buffer = bufnr, desc = "Go to declaration" })

		-- Only for max_width; Neovim maps K to hover already
		vim.keymap.set("n", "K", function()
			vim.lsp.buf.hover({ max_width = 120 })
		end, { buffer = bufnr, desc = "Show documentation" })

		vim.keymap.set("n", "<leader>cf", function()
			vim.lsp.buf.code_action({
				context = { only = { "quickfix" } },
				apply = true,
			})
		end, { buffer = bufnr, desc = "Apply fix at cursor" })
	end,
})
