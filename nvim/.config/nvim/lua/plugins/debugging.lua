vim.pack.add({
	{ src = "https://codeberg.org/mfussenegger/nvim-dap" },
})

local dap = require("dap")

-- gdb 14.0+ speaks DAP natively; rust-gdb is the same with Rust pretty-printers
local function gdb_adapter(command)
	return {
		type = "executable",
		command = command,
		args = { "--interpreter=dap", "--eval-command", "set print pretty on" },
	}
end

dap.adapters.gdb = gdb_adapter("gdb")
dap.adapters["rust-gdb"] = gdb_adapter("rust-gdb")

dap.adapters.delve = function(callback, config)
	if config.mode == "remote" and config.request == "attach" then
		callback({
			type = "server",
			host = config.host or "127.0.0.1",
			port = config.port or "38697",
		})
	else
		callback({
			type = "server",
			port = "${port}",
			executable = {
				command = "dlv",
				args = { "dap", "-l", "127.0.0.1:${port}", "--log", "--log-output=dap" },
			},
		})
	end
end

-- `program` is prompted for rather than guessed: neither gdb config builds the
-- binary, so the path depends on how the project was compiled.
local function prompt_program(default_dir)
	return function()
		return vim.fn.input("Path to executable: ", vim.fn.getcwd() .. default_dir, "file")
	end
end

local function prompt_args()
	return vim.split(vim.fn.input("Arguments: "), " ", { trimempty = true })
end

local function gdb_configurations(adapter, default_dir)
	return {
		{
			name = "Launch",
			type = adapter,
			request = "launch",
			program = prompt_program(default_dir),
			args = prompt_args,
			cwd = "${workspaceFolder}",
			stopAtBeginningOfMainSubprogram = false,
		},
		{
			name = "Attach to process",
			type = adapter,
			request = "attach",
			program = prompt_program(default_dir),
			pid = function()
				return require("dap.utils").pick_process({ filter = vim.fn.input("Executable name (filter): ") })
			end,
			cwd = "${workspaceFolder}",
		},
	}
end

dap.configurations.c = gdb_configurations("gdb", "/")
dap.configurations.cpp = dap.configurations.c
dap.configurations.rust = gdb_configurations("rust-gdb", "/target/debug/")

--- `-test.run` for the Test/Fuzz function enclosing the cursor. Subtests
--- (t.Run) are not narrowed to: the whole parent test runs.
local function test_at_cursor()
	local node = vim.treesitter.get_node()
	while node and node:type() ~= "function_declaration" do
		node = node:parent()
	end
	local name = node and vim.treesitter.get_node_text(node:field("name")[1], 0)
	if not (name and (name:match("^Test") or name:match("^Fuzz"))) then
		vim.notify("Cursor is not inside a Test or Fuzz function", vim.log.levels.WARN)
		return dap.ABORT
	end
	return { "-test.run", "^" .. name .. "$" }
end

-- The package directory, not ${file}: `dlv debug main.go` compiles that file
-- alone, so anything defined in its siblings is undefined.
dap.configurations.go = {
	{
		type = "delve",
		name = "Debug package",
		request = "launch",
		program = "${fileDirname}",
		args = prompt_args,
	},
	{
		type = "delve",
		name = "Debug test at cursor",
		request = "launch",
		mode = "test",
		program = "${fileDirname}",
		args = test_at_cursor,
	},
	{
		type = "delve",
		name = "Debug package tests",
		request = "launch",
		mode = "test",
		program = "${fileDirname}",
	},
	{
		type = "delve",
		name = "Attach to process",
		request = "attach",
		mode = "local",
		processId = function()
			return require("dap.utils").pick_process({ filter = vim.fn.input("Executable name (filter): ") })
		end,
	},
}

vim.fn.sign_define("DapBreakpoint", { text = "●", texthl = "DapBreakpoint", linehl = "", numhl = "" })
vim.fn.sign_define("DapBreakpointCondition", { text = "◆", texthl = "DapBreakpoint", linehl = "", numhl = "" })
vim.fn.sign_define("DapStopped", { text = "▶", texthl = "DapStopped", linehl = "DapStopped", numhl = "" })

vim.keymap.set("n", "<leader>gdb", dap.toggle_breakpoint, { desc = "Toggle breakpoint" })
vim.keymap.set("n", "<leader>gdB", function()
	dap.set_breakpoint(vim.fn.input("Breakpoint condition: "))
end, { desc = "Conditional breakpoint" })
vim.keymap.set("n", "<leader>gdc", dap.continue, { desc = "Continue / Launch" })
vim.keymap.set("n", "<leader>gds", dap.step_over, { desc = "Step over" })
vim.keymap.set("n", "<leader>gdi", dap.step_into, { desc = "Step into" })
vim.keymap.set("n", "<leader>gdo", dap.step_out, { desc = "Step out" })
vim.keymap.set("n", "<leader>gdr", dap.repl.open, { desc = "Open REPL" })
vim.keymap.set("n", "<leader>gdl", dap.run_last, { desc = "Run last" })
vim.keymap.set("n", "<leader>gdt", dap.terminate, { desc = "Terminate" })
vim.keymap.set({ "n", "x" }, "<leader>gdh", function()
	require("dap.ui.widgets").hover()
end, { desc = "Hover variable or selection" })
vim.keymap.set("n", "<leader>gdF", function()
	local widgets = require("dap.ui.widgets")
	widgets.centered_float(widgets.frames)
end, { desc = "Show frames" })
vim.keymap.set("n", "<leader>gdS", function()
	local widgets = require("dap.ui.widgets")
	widgets.centered_float(widgets.scopes)
end, { desc = "Show scopes" })
