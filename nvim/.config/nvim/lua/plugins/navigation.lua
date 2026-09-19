vim.pack.add({
	{ src = "https://github.com/folke/which-key.nvim" },
	{ src = "https://github.com/tpope/vim-fugitive" },
	{ src = "https://github.com/stevearc/oil.nvim" },
	{ src = "https://github.com/refractalize/oil-git-status.nvim" },
	{ src = "https://github.com/echasnovski/mini.icons" },
	{ src = "https://github.com/yorickpeterse/nvim-jump" },
	{ src = "https://github.com/ibhagwan/fzf-lua" },
})

local fzf = require("fzf-lua")
local oil = require("oil")

require("which-key").setup({
	preset = "helix",
})

fzf.setup({
	files = {
		-- Git icons are matched against paths relative to the picker's cwd, so the
		-- default repo-root-relative output draws none from a subdirectory. Must
		-- live here, not in a per-call opt: the child process that does entry
		-- processing reads this from the config, not from the call.
		git_status_cmd = {
			"git",
			"-c",
			"color.status=false",
			"-c",
			"status.relativePaths=true",
			"--no-optional-locks",
			"status",
			"--short",
		},
	},
})

-- Also upgrades other plugins' prompts, e.g. agentic.nvim's `\m` model selector.
fzf.register_ui_select()

vim.keymap.set("n", "<leader>gs", vim.cmd.Git, { desc = "Fugitive git command" })

oil.setup({
	default_file_explorer = true,
	win_options = {
		-- oil-git-status.nvim draws the index in the left column, the working tree
		-- in the right one.
		signcolumn = "yes:2",
	},
	view_options = {
		show_hidden = true,
	},
	preview = {
		max_width = 0.9,
		min_width = { 40, 0.4 },
		max_height = 0.9,
		min_height = { 5, 0.1 },
	},
	float = {
		max_width = math.floor(vim.o.columns * 0.66),
		max_height = math.floor(vim.o.lines * 0.66),
	},
	keymaps = {
		["<Esc><Esc>"] = { "actions.close", mode = "n" },
	},
})

require("oil-git-status").setup()

-- Scheduled and guarded because OilEnter also fires for buffers that aren't the
-- current one yet.
vim.api.nvim_create_autocmd("User", {
	group = vim.api.nvim_create_augroup("OilPreview", { clear = true }),
	pattern = "OilEnter",
	callback = vim.schedule_wrap(function(args)
		if vim.api.nvim_get_current_buf() == args.data.buf and oil.get_current_dir() then
			require("oil.actions").preview.callback()
		end
	end),
	desc = "Open the oil preview automatically",
})

vim.keymap.set("n", "<leader>pv", function()
	if vim.o.lines >= 40 and vim.o.columns >= 120 then
		oil.open_float()
	else
		oil.open()
	end
end, { desc = "Open file explorer" })

vim.keymap.set({ "n", "x", "o" }, "<leader>f", require("jump").start, { desc = "Jump to label" })

-- Terraform and this config come first: their markers sit below the git root and
-- staying inside the module is the point. The language markers only get reached
-- outside a repo, where there is no better guess.
local function get_project_root()
	return vim.fs.root(0, { ".terraform", ".terraform.lock.hcl" })
		or vim.fs.root(0, { "nvim-pack-lock.json" })
		or require("config.git").root(vim.api.nvim_buf_get_name(0))
		or vim.fs.root(0, {
			"Cargo.toml",
			"go.mod",
			"pyproject.toml",
			"requirements.txt",
			"pom.xml",
			"build.gradle",
			".luarc.json",
		})
		or vim.fn.getcwd()
end

local function submodules()
	local git_root = require("config.git").root(vim.api.nvim_buf_get_name(0))
	if not git_root then
		return {}
	end
	local paths = vim.fn.systemlist({ "git", "-C", git_root, "submodule", "--quiet", "foreach", "echo $sm_path" })
	return vim.v.shell_error == 0 and paths or {}
end

-- fd and rg only read the outer repo's ignore files, so submodules (vendored
-- trees, usually large) would flood the pickers.
local function submodule_excludes()
	local fd_args, rg_args = "", ""
	for _, sub in ipairs(submodules()) do
		fd_args = fd_args .. " --exclude " .. vim.fn.shellescape(sub)
		rg_args = rg_args .. "-g " .. vim.fn.shellescape("!" .. sub) .. " "
	end
	return fd_args, rg_args
end

vim.keymap.set("n", "<leader>pf", function()
	local fd_args, rg_args = submodule_excludes()
	fzf.files({
		cwd = get_project_root(),
		fd_opts = fzf.defaults.files.fd_opts .. fd_args,
		rg_opts = "--hidden --no-require-git " .. rg_args .. fzf.defaults.files.rg_opts,
		git_icons = true,
	})
end, { desc = "Fuzzy find project files" })

vim.keymap.set("n", "<leader>ps", function()
	local _, rg_args = submodule_excludes()
	fzf.live_grep({
		cwd = get_project_root(),
		rg_opts = "--hidden --no-require-git " .. rg_args .. fzf.defaults.grep.rg_opts,
	})
end, { desc = "Live grep project text" })

vim.keymap.set("n", "<leader><space>", fzf.buffers, { desc = "Fuzzy find open buffers" })

vim.keymap.set("n", "<leader>gf", function()
	local pathspecs = {}
	for _, sub in ipairs(submodules()) do
		-- Quoted because fzf-lua hands `cmd` to `sh`, where the parens in
		-- `:(exclude)` are a syntax error.
		table.insert(pathspecs, vim.fn.shellescape(":(exclude)" .. sub))
	end
	fzf.git_files({ cmd = "git ls-files --exclude-standard -- . " .. table.concat(pathspecs, " ") })
end, { desc = "Fuzzy find tracked Git files" })

vim.keymap.set("n", "<leader>gc", fzf.git_status, { desc = "Fuzzy find changed Git files (status)" })

vim.api.nvim_create_autocmd("BufEnter", {
	group = vim.api.nvim_create_augroup("AutoChdirProjectRoot", { clear = true }),
	callback = function(args)
		if vim.bo[args.buf].buftype ~= "" or vim.api.nvim_buf_get_name(args.buf) == "" then
			return
		end
		local root = get_project_root()
		if root and root ~= vim.fn.getcwd() then
			vim.api.nvim_set_current_dir(root)
		end
	end,
	desc = "Follow the project root with the cwd",
})
