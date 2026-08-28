return {
	cmd = { "lua-language-server" },
	root_markers = { ".luarc.json", ".luarc.jsonc" },
	filetypes = { "lua" },
	settings = {
		Lua = {
			completion = { callSnippet = "Both" },
			hint = { enable = true },
			workspace = {
				library = {
					vim.env.VIMRUNTIME,
				},
			},
			runtime = { version = "LuaJIT" },
		},
	},
}
