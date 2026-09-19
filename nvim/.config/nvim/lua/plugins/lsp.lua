local fzf = require("fzf-lua")

-- Blink owns the completion capabilities, so start from its set and add ours on
-- top. vim.lsp.completion.enable() stays off for the same reason.
vim.lsp.config("*", {
	capabilities = vim.tbl_deep_extend("force", require("blink.cmp").get_lsp_capabilities(nil, true), {
		textDocument = {
			semanticTokens = {
				multilineTokenSupport = true,
			},
		},
	}),
})

-- Each name resolves to the matching lsp/<name>.lua
vim.lsp.enable({
	"luals",
	"rust",
	"gopls",
	"bashls",
	"terraform",
})

vim.diagnostic.config({
	float = { border = "rounded" },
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
			-- opt_local, not the window options: attach can fire while another
			-- window is current
			vim.opt_local.foldexpr = "v:lua.vim.lsp.foldexpr()"
			vim.opt_local.foldmethod = "expr"
			-- No foldtext here on purpose. Setting vim.lsp.foldtext() buffer-local
			-- would work, but it returns a bare string, so the fold line would lose
			-- its highlighting and line count in exactly the buffers LSP folding is
			-- active in. The global foldtext in plugins/formatting calls it and
			-- keeps both; what this block enables is the collapsedText it reads.
		end

		if client:supports_method("textDocument/documentSymbol") then
			vim.keymap.set("n", "<leader>ss", fzf.lsp_document_symbols, { buffer = bufnr, desc = "Find symbol" })
		end

		if client:supports_method("workspace/symbol") then
			-- The live variant re-queries the server on every keystroke instead of
			-- fuzzy-filtering one up-front dump, which is what servers that cap their
			-- result count (gopls, rust-analyzer) actually expect.
			--
			-- cwd_only drops hits from outside the project: servers happily answer
			-- with symbols from their dependency caches (~/.cargo, ~/.rustup,
			-- GOPATH/pkg/mod), which bury the ones we came for.
			local root = client.root_dir

			vim.keymap.set("n", "<leader>sS", function()
				fzf.lsp_live_workspace_symbols({ cwd = root, cwd_only = root ~= nil })
			end, { buffer = bufnr, desc = "Find symbol in project" })
		end

		vim.keymap.set("n", "gd", fzf.lsp_definitions, { buffer = bufnr, desc = "Go to definition" })
		vim.keymap.set("n", "gr", fzf.lsp_references, { buffer = bufnr, desc = "Find references" })
		vim.keymap.set("n", "gI", fzf.lsp_implementations, { buffer = bufnr, desc = "Go to implementation" })
		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buffer = bufnr, desc = "Go to declaration" })

		vim.keymap.set("n", "K", function()
			vim.lsp.buf.hover({ border = "rounded", max_width = 120 })
		end, { buffer = bufnr, desc = "Show documentation" })

		-- No code action mapping: Neovim 0.11+ maps 'gra' natively.
		vim.keymap.set("n", "<leader>cf", function()
			vim.lsp.buf.code_action({
				context = { only = { "quickfix" } },
				apply = true,
			})
		end, { buffer = bufnr, desc = "Apply fix at cursor" })
	end,
})
