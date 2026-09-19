return {
	-- `start` is required: without a subcommand the binary prints its usage and
	-- exits, so the client never initializes and nothing attaches.
	cmd = { "bash-language-server", "start" },
	filetypes = { "sh", "bash", "zsh" },
	settings = {
		-- nvim-lint already runs shellcheck for sh and bash, so bashls's built-in
		-- copy only duplicates every diagnostic -- and on zsh it reports a single
		-- "ShellCheck only supports sh/bash/dash/ksh" error instead of anything
		-- useful. An empty path is how bashls is told to skip it.
		bashIde = { shellcheckPath = "" },
	},
}
