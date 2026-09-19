return {
	cmd = { "terraform-ls", "serve" },
	root_markers = { ".terraform.lock.hcl", "backend.tf" },
	-- terraform-vars is what .tfvars detects as, and tf is what an empty or
	-- comment-only .tf falls back to (see vim.filetype.detect's `tf`, which needs
	-- one substantive line to commit to terraform).
	filetypes = { "terraform", "terraform-vars", "tf" },
}
