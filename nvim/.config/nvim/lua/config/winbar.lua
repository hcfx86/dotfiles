local root = require("config.root")
local statusline = require("config.statusline")

-- The filename is already on the tabline and statusline, so this shows scope.

local M = {}

--- Filetypes whose plugin draws its own winbar (registered in plugins/ai.lua).
M.plugin_owned = {}

--- Filetypes that get no winbar row at all.
M.hidden = {}

local SEP = " › "
local MAX_CRUMBS = 4
local MAX_NAME = 40

-- Substrings, since node types are grammar-specific. Unnamed hits are dropped
-- later, when no name resolves.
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

local function matches_any(text, needles)
	for _, needle in ipairs(needles) do
		if text:find(needle, 1, true) then
			return true
		end
	end
	return false
end

local function is_scope(node_type, filetype)
	-- `block` alone is a loop body in most grammars; go's `type Foo struct {`
	-- is a type_spec, which the "type" exclusion would otherwise drop
	if node_type == "section" or node_type == "type_spec" or (node_type == "block" and HCL_FILETYPES[filetype]) then
		return true
	end
	return matches_any(node_type, SCOPE_KINDS) and not matches_any(node_type, NOT_SCOPES)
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

	-- go `func (s *Server[T]) Handle(` reads `Server.Handle`, as rust's impl does
	local receiver = node_type == "method_declaration" and node:field("receiver")[1]
	local receiver_type = receiver and receiver:named_child(0) and receiver:named_child(0):field("type")[1]
	if name and receiver_type then
		return node_text(receiver_type, bufnr):gsub("^%*", ""):gsub("%[.*$", "") .. "." .. node_text(name, bufnr)
	end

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

--- Enclosing scopes, outermost first; nil without a parser or at top level.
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

	-- when narrow, the outer scopes go first
	if #crumbs > MAX_CRUMBS then
		crumbs = { "…", unpack(crumbs, #crumbs - MAX_CRUMBS + 1) }
	end
	return crumbs
end

local function path_crumbs(path)
	return vim.split(path, "/", { trimempty = true })
end

--- Relative to the git root (prefixed by the repo name), else `~`-shortened.
local function directory_crumbs(bufnr)
	local name = vim.api.nvim_buf_get_name(bufnr)
	if name == "" then
		return nil
	end
	local dir = vim.fs.dirname(name)
	local git_root = root.git(name)
	if git_root then
		local crumbs = { vim.fs.basename(git_root) }
		-- relpath answers "." for the root itself, which is not a crumb
		local relative = vim.fs.relpath(git_root, dir)
		if relative and relative ~= "." then
			vim.list_extend(crumbs, path_crumbs(relative))
		end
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
	return " " .. statusline.escape(table.concat(crumbs, SEP)) .. " "
end

--- Special buftypes other than Oil (acwrite) and quickfix have no crumbs.
local function has_crumbs(bufnr)
	local filetype = vim.bo[bufnr].filetype
	if M.hidden[filetype] then
		return false
	end
	local buftype = vim.bo[bufnr].buftype
	return filetype == "oil" or buftype == "" or buftype == "quickfix"
end

-- Uses statusline_winid: evaluated per window, not for the current one.
function _G.InkWinbar()
	local winid = vim.g.statusline_winid
	local bufnr = vim.api.nvim_win_get_buf(winid)
	if not has_crumbs(bufnr) then
		return ""
	end

	if vim.bo[bufnr].filetype == "oil" then
		return render(oil_crumbs(bufnr))
	end
	if vim.bo[bufnr].buftype == "quickfix" then
		return render({ quickfix_title(winid) })
	end
	return render(scope_crumbs(winid, bufnr) or directory_crumbs(bufnr))
end

-- Per window, not global: an empty local 'winbar' defers to the global one, and
-- even an empty-rendering expression reserves a row.
local function sync_winbar()
	for _, win in ipairs(vim.api.nvim_list_wins()) do
		local bufnr = vim.api.nvim_win_get_buf(win)
		-- Skip floats: ui2's 1-2 line cmdline/message windows throw E36 with a winbar
		local skip = vim.api.nvim_win_get_config(win).relative ~= "" or M.plugin_owned[vim.bo[bufnr].filetype]
		if not skip then
			if not has_crumbs(bufnr) then
				vim.wo[win].winbar = ""
			elseif vim.wo[win].winbar == "" then
				vim.wo[win].winbar = "%!v:lua.InkWinbar()"
			end
		end
	end
end

vim.api.nvim_create_autocmd({ "BufWinEnter", "WinEnter", "TabEnter" }, {
	group = vim.api.nvim_create_augroup("InkWinbarSync", { clear = true }),
	callback = function()
		vim.schedule(sync_winbar)
	end,
	desc = "Grant the scope-breadcrumb winbar to the windows no plugin owns",
})
sync_winbar()

-- The winbar doesn't redraw on cursor movement by itself
vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
	group = vim.api.nvim_create_augroup("InkWinbar", { clear = true }),
	callback = function()
		vim.cmd.redrawstatus()
	end,
	desc = "Refresh the scope breadcrumb after the cursor settles",
})

return M
