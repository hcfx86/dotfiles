return {
	cmd = { "rust-analyzer" },
	root_markers = { "Cargo.toml" },
	filetypes = { "rust" },
	-- Off by default; rust-analyzer fixes up code as `=` and `.` are typed
	on_attach = function(client)
		vim.lsp.on_type_formatting.enable(true, { client_id = client.id })
	end,
	settings = {
		["rust-analyzer"] = {
			cargo = {
				allFeatures = true,
				loadOutDirsFromCheck = true,
				runBuildScripts = true,
			},
			check = {
				command = "clippy",
			},
			completion = {
				autoself = { enable = true },
			},
			diagnostics = {
				enable = true,
				experimental = { enable = false },
			},
			workspace = {
				symbol = {
					search = {
						-- Keep workspace/symbol on our own crates. Appending '#' or
						-- '*' to a query still reaches dependencies and the sysroot
						-- when that is what you want.
						scope = "workspace",
					},
				},
			},
			procMacro = {
				enable = true,
				ignored = {
					["async-trait"] = { "async_trait" },
					["napi-derive"] = { "napi" },
					["async-recursion"] = { "async_recursion" },
				},
			},
		},
	},
}
