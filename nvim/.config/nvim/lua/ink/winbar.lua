local root = require("config.root")

-- The filename already lives on the tabline and statusline, so the winbar shows
-- where the cursor is instead: the enclosing scopes in code, the directory in
-- Oil, and the directory of the file when there is no scope to show.

local SEP = " › "
local MAX_CRUMBS = 4
local MAX_NAME = 40

-- Node types are grammar-specific, so match by substring instead of listing
-- every language's names. An unnamed hit (anonymous function, python's root
-- `module`) is dropped later, when no name can be resolved.
local SCOPE_KINDS = {
	"function",
	"method",
	"class",
	"struct",
	"enum",
	"trait",
	"impl",
	"interface",
	"module",
	"namespace",
	"union",
	"mod_item",
}
local NOT_SCOPES =
	{ "call", "invocation", "type", "parameter", "declarator", "expression", "pattern", "body", "variant", "modifiers" }

local HCL_FILETYPES = { terraform = true, hcl = true, ["terraform-vars"] = true }

local function is_scope(node_type, filetype)
	-- too generic to match by substring: `block` is a loop body in most grammars
	if node_type == "section" or (node_type == "block" and HCL_FILETYPES[filetype]) then
		return true
	end
	local matches = false
	for _, kind in ipairs(SCOPE_KINDS) do
		if node_type:find(kind, 1, true) then
			matches = true
			break
		end
	end
	if not matches then
		return false
	end
	for _, bad in ipairs(NOT_SCOPES) do
		if node_type:find(bad, 1, true) then
			return false
		end
	end
	return true
end

local function node_text(node, bufnr)
	local text = vim.treesitter.get_node_text(node, bufnr)
	return vim.trim((text:match("[^\n]*"):gsub("%s+", " ")))
end

local function scope_name(node, bufnr, filetype)
	local node_type = node:type()

	-- markdown: a `section` opens at its heading
	if node_type == "section" then
		local heading = node:child(0)
		local content = heading and heading:field("heading_content")[1]
		return content and node_text(content, bufnr)
	end

	-- hcl: `resource "aws_instance" "web" {` has no name field, only a header
	if node_type == "block" and HCL_FILETYPES[filetype] then
		local pieces = {}
		for child in node:iter_children() do
			local child_type = child:type()
			if child_type == "block_start" then
				break
			elseif child_type == "identifier" or child_type == "string_lit" then
				table.insert(pieces, (node_text(child, bufnr):gsub('"', "")))
			end
		end
		return #pieces > 0 and table.concat(pieces, ".") or nil
	end

	local name = node:field("name")[1]
	if name then
		return node_text(name, bufnr)
	end

	-- rust `impl Foo {` names its target, not itself
	if node_type:find("impl", 1, true) then
		local target = node:field("type")[1]
		return target and node_text(target, bufnr)
	end

	-- C-family: the name sits at the bottom of a declarator chain
	local declarator = node:field("declarator")[1]
	for _ = 1, 4 do
		if declarator == nil then
			break
		end
		if declarator:type():find("identifier", 1, true) then
			return node_text(declarator, bufnr)
		end
		declarator = declarator:field("declarator")[1]
	end
end

local function truncate(text)
	if vim.api.nvim_strwidth(text) <= MAX_NAME then
		return text
	end
	return vim.fn.strcharpart(text, 0, MAX_NAME - 1) .. "…"
end

--- Enclosing scopes of the window's cursor, outermost first; nil when there is no
--- parser or the cursor sits at the top level.
local function scope_crumbs(winid, bufnr)
	if not vim.treesitter.highlighter.active[bufnr] then
		return nil
	end

	local row, col = unpack(vim.api.nvim_win_get_cursor(winid))
	local ok, node = pcall(vim.treesitter.get_node, { bufnr = bufnr, pos = { row - 1, col } })
	if not ok or node == nil then
		return nil
	end

	local filetype = vim.bo[bufnr].filetype
	local crumbs = {}
	while node do
		if is_scope(node:type(), filetype) then
			local name = scope_name(node, bufnr, filetype)
			if name and name ~= "" then
				table.insert(crumbs, 1, truncate(name))
			end
		end
		node = node:parent()
	end
	if #crumbs == 0 then
		return nil
	end

	-- keep the innermost scopes; the outer ones are the first to go when narrow
	if #crumbs > MAX_CRUMBS then
		crumbs = { "…", unpack(crumbs, #crumbs - MAX_CRUMBS + 1) }
	end
	return crumbs
end

local function path_crumbs(path)
	local crumbs = {}
	for part in path:gmatch("[^/]+") do
		table.insert(crumbs, part)
	end
	return crumbs
end

--- Directory of the file, relative to its git root (prefixed by the repo name),
--- or `~`-shortened outside a repo.
local function directory_crumbs(bufnr)
	local name = vim.api.nvim_buf_get_name(bufnr)
	if name == "" then
		return nil
	end
	local dir = vim.fs.dirname(name)
	local git_root = root.git(name)
	if git_root then
		local relative = dir:sub(#git_root + 2)
		local crumbs = { vim.fs.basename(git_root) }
		vim.list_extend(crumbs, path_crumbs(relative))
		return crumbs
	end
	return path_crumbs(vim.fn.fnamemodify(dir, ":~"))
end

local function oil_crumbs(bufnr)
	local dir = require("oil").get_current_dir(bufnr)
	-- remote adapters (oil-ssh://) have no local directory
	return dir and path_crumbs(vim.fn.fnamemodify(dir, ":~")) or nil
end

local function quickfix_title(winid)
	local info = vim.fn.getwininfo(winid)[1]
	local list = info.loclist == 1 and vim.fn.getloclist(winid, { title = 0, size = 0 })
		or vim.fn.getqflist({ title = 0, size = 0 })
	return ("%s (%d)"):format(list.title, list.size)
end

local function render(crumbs)
	if crumbs == nil or #crumbs == 0 then
		return ""
	end
	-- `%` is a statusline item introducer; names come from files and directories
	return " " .. table.concat(crumbs, SEP):gsub("%%", "%%%%") .. " "
end

-- Evaluated per window, so it reads the window being drawn, not the current one.
function _G.InkWinbar()
	local winid = vim.g.statusline_winid
	local bufnr = vim.api.nvim_win_get_buf(winid)
	local filetype = vim.bo[bufnr].filetype
	local buftype = vim.bo[bufnr].buftype

	-- sync_winbar below never assigns this to an Agentic* window in the first
	-- place; kept as a fallback in case some window ends up here unmanaged.
	if vim.startswith(filetype, "Agentic") then
		return ""
	end
	if filetype == "oil" then
		return render(oil_crumbs(bufnr))
	end
	if buftype == "quickfix" then
		return render({ quickfix_title(winid) })
	end
	-- help, terminal, prompts, scratch: no file to derive anything from
	if buftype ~= "" then
		return ""
	end

	return render(scope_crumbs(winid, bufnr) or directory_crumbs(bufnr))
end

-- Granted per window rather than set as a single global default so that
-- plugins/ai.lua's blank Agentic panels can have no winbar row at all, not
-- just an empty one: per :h 'winbar' (a "global or local to window" option),
-- an empty *local* value silently defers to the *global* one, so as long as
-- the global default were non-empty, every window without its own override
-- -- including ones showing nothing -- would still reserve the row.
--
-- AgenticChat and AgenticInput are left alone entirely (never assigned
-- anything, not even ""): agentic.nvim's own window_decoration renders their
-- winbar itself (see the `headers.chat` config hook in plugins/ai.lua), and
-- it only does that when it finds a window with an empty *current* winbar
-- the first time it ever checks (a one-shot, plugin-lifetime cache -- see
-- has_line_plugin in window_decoration.lua). A previous version of this had
-- user write its own competing winbar to the chat window, which fought that
-- cache and made the chat winbar flicker back to agentic.nvim's plain
-- default unpredictably; leaving both windows fully untouched avoids that.
local OWNED_BY_AGENTIC = { AgenticChat = true, AgenticInput = true }

local function sync_winbar()
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		-- floats include Nvim's own cmdline/message windows (filetype msg/dialog/
		-- cmd/pager), which are only 1-2 lines tall: forcing a winbar row onto one
		-- of those leaves no room for its content and throws E36.
		if vim.api.nvim_win_get_config(win).relative ~= "" then
			goto continue
		end
		local filetype = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
		if OWNED_BY_AGENTIC[filetype] then
			-- intentionally untouched, see comment above
		elseif vim.startswith(filetype, "Agentic") then
			vim.wo[win].winbar = ""
		elseif vim.wo[win].winbar == "" then
			vim.wo[win].winbar = "%!v:lua.InkWinbar()"
		end
		::continue::
	end
end

vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "TabEnter" }, {
	group = vim.api.nvim_create_augroup("InkWinbarSync", { clear = true }),
	callback = function()
		vim.schedule(sync_winbar)
	end,
	desc = "Grant the scope-breadcrumb winbar to windows plugins/ai.lua doesn't own",
})
sync_winbar()

-- The winbar isn't redrawn on cursor movement by itself, so a scope change
-- would show up late. CursorHold fires after 'updatetime' of idling.
vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
	group = vim.api.nvim_create_augroup("InkWinbar", { clear = true }),
	callback = function()
		vim.cmd("redrawstatus")
	end,
	desc = "Refresh the scope breadcrumb after the cursor settles",
})
