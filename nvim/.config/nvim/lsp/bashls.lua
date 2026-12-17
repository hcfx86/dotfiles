return {
	cmd = { "bash-language-server", "start" },
	filetypes = { "sh", "bash", "zsh" },
	settings = {
		-- Empty disables it: nvim-lint already runs shellcheck, and on zsh it
		-- only reports "ShellCheck only supports sh/bash/dash/ksh".
		bashIde = { shellcheckPath = "" },
	},
}
