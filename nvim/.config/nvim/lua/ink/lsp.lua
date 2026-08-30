vim.lsp.enable({
	"luals",
	"rust",
	"gopls",
	"bashls",
	"terraform",
})

vim.lsp.config("*", {
	capabilities = {
		textDocument = {
			semanticTokens = {
				multilineTokenSupport = true,
			},
		},
	},
})

vim.diagnostic.config({
	float = { border = "rounded" },
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("UserLspConfig", { clear = true }),
	callback = function(args)
		local client = assert(vim.lsp.get_client_by_id(args.data.client_id))

		-- args.buf guarantees acting on the buffer that triggered the attach
		local bufnr = args.buf

		if client:supports_method("textDocument/inlayHint") then
			vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })

			vim.keymap.set("n", "<leader>th", function()
				local is_enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr })
				vim.lsp.inlay_hint.enable(not is_enabled, { bufnr = bufnr })
			end, { buffer = bufnr, desc = "Toggle Inlay Hints" })
		end
		if client:supports_method("textDocument/foldingRange") then
			-- opt_local scopes this to the attached buffer, not whichever
			-- window happens to be current when attach fires
			vim.opt_local.foldexpr = "v:lua.vim.lsp.foldexpr()"
			vim.opt_local.foldmethod = "expr"
		end

		vim.keymap.set("n", "gd", function()
			require("fzf-lua").lsp_definitions()
		end, { buffer = bufnr, desc = "Go to definition" })

		vim.keymap.set("n", "gr", function()
			require("fzf-lua").lsp_references()
		end, { buffer = bufnr, desc = "Find references" })

		vim.keymap.set("n", "gI", function()
			require("fzf-lua").lsp_implementations()
		end, { buffer = bufnr, desc = "Go to implementation" })

		vim.keymap.set("n", "gD", vim.lsp.buf.declaration, { buffer = bufnr, desc = "Go to declaration" })

		vim.keymap.set("n", "K", function()
			vim.lsp.buf.hover({ border = "rounded", max_width = 120 })
		end, { buffer = bufnr, desc = "Show documentation" })

		-- Neovim 0.11+ maps 'gra' to code actions natively.

		vim.keymap.set("n", "<leader>cf", function()
			vim.lsp.buf.code_action({
				context = { only = { "quickfix" } },
				apply = true,
			})
		end, { buffer = bufnr, desc = "Apply fix at cursor" })
	end,
})

-- Native LSP completion (vim.lsp.completion.enable) is intentionally not used
-- here: blink.cmp (plugins/ai/init.lua) owns the completion UI and menu.
