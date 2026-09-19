-- Skip files whose modification time hasn't changed since the last run.
cache = true

ignore = {
	"122", -- Setting a read-only field of a global variable.
	"212", -- Unused argument (named args read better than "_" in callbacks)
}

read_globals = {
	"vim",
}
