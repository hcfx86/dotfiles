-- Rerun tests only if their modification time changed.
cache = true

ignore = {
	"122", -- Setting a read-only field of a global variable.
	"212", -- Unused argument (named args read better than "_" in callbacks)
}

-- Global objects defined by the C code
read_globals = {
	"vim",
	"Snacks",
}

files["snippets/*.lua"] = { ignore = { "211", "631" } }
