return {
	cmd = { "gopls" },
	-- go.work first: one server for the whole workspace, not one per module
	root_markers = { "go.work", "go.mod" },
	filetypes = { "go", "gomod", "gowork" },
	-- Lenses run server-side commands, so they work without client handlers
	on_attach = function(client)
		vim.lsp.codelens.enable(true, { client_id = client.id })
	end,
	settings = {
		gopls = {
			usePlaceholders = true,
			-- Defaults (tidy, upgrade_dependency, generate, …) plus run test/benchmark
			codelenses = { test = true },
			analyses = {
				shadow = true,
				-- golangci-lint's `unused` reports these, plus unused fields and types
				unusedfunc = false,
			},
			["ui.inlayhint.hints"] = {
				compositeLiteralFields = true,
				constantValues = true,
				parameterNames = true,
				assignVariableTypes = true,
				functionTypeParameters = true,
				rangeVariableTypes = true,
			},
		},
	},
}
