-- Every lookup here walks the filesystem upward or shells out, and the callers
-- sit on hot paths (BufEnter, tabline redraws, every picker), so results are
-- memoised per directory and dropped when the cwd moves.
local M = {}

local git_cache = {}
local project_cache = {}
local submodule_cache = {}

local function dir_of(path)
	return vim.fn.fnamemodify(path, ":p:h")
end

--- Returns the git root containing `path` (file or directory), or nil.
function M.git(path)
	local dir = dir_of(path)
	if git_cache[dir] == nil then
		git_cache[dir] = vim.fs.root(dir, ".git") or false
	end
	return git_cache[dir] or nil
end

-- Terraform and this config come first: their markers sit below the git root and
-- staying inside the module is the point. The language markers only get reached
-- outside a repo, where there is no better guess.
local function find_project(dir, path)
	return vim.fs.root(dir, { ".terraform", ".terraform.lock.hcl" })
		or vim.fs.root(dir, { "nvim-pack-lock.json" })
		or M.git(path)
		or vim.fs.root(dir, {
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

--- Returns the project root containing `path`, falling back to the cwd.
function M.project(path)
	local dir = dir_of(path)
	if project_cache[dir] == nil then
		project_cache[dir] = find_project(dir, path)
	end
	return project_cache[dir]
end

--- Returns the submodule paths of the repo containing `path`, relative to its
--- root. Empty outside a repo.
function M.submodules(path)
	local root = M.git(path)
	if not root then
		return {}
	end
	if submodule_cache[root] == nil then
		-- Blocking and spawns a shell per submodule, so it must not run on
		-- every picker invocation - cache per repo root instead.
		local paths = vim.fn.systemlist({ "git", "-C", root, "submodule", "--quiet", "foreach", "echo $sm_path" })
		submodule_cache[root] = vim.v.shell_error == 0 and paths or {}
	end
	return submodule_cache[root]
end

vim.api.nvim_create_autocmd("DirChanged", {
	group = vim.api.nvim_create_augroup("RootCache", { clear = true }),
	callback = function()
		git_cache, project_cache, submodule_cache = {}, {}, {}
	end,
	desc = "Drop the cached roots when the cwd moves",
})

return M
