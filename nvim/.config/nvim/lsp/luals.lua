return {
	cmd = { "lua-language-server" },
	root_markers = { ".luarc.json", ".luarc.jsonc" },
	filetypes = { "lua" },
	settings = {
		Lua = {
			completion = { callSnippet = "Both" },
			hint = { enable = true },
			workspace = {
				-- VIMRUNTIME alone only covers vim.*, not the plugin APIs this
				-- config calls. vim.pack installs into pack/core/opt, so glob the
				-- lua/ directory out of each one.
				library = vim.list_extend(
					{ vim.env.VIMRUNTIME },
					vim.fn.glob(vim.fn.stdpath("data") .. "/site/pack/core/opt/*/lua", false, true)
				),
			},
			runtime = { version = "LuaJIT" },
		},
	},
}
