vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

local function map(mode, lhs, rhs, opts)
	vim.keymap.set(mode, lhs, rhs, vim.tbl_extend("force", { noremap = true, silent = true }, opts or {}))
end

map("n", "<leader>sn", "<cmd>noautocmd w <CR>", { desc = "Save without formatting" })

map("n", "x", '"_x', { desc = "Remove character under cursor without clipboard" })

map("n", "n", "nzzzv", { desc = "Find next occurrence of search" })
map("n", "N", "Nzzzv", { desc = "Find previous occurrence of search" })

map("n", "<Tab>", ":bnext<CR>", { desc = "Switch to next buffer" })
map("n", "<S-Tab>", ":bprev<CR>", { desc = "Switch to previous buffer" })
map("n", "<leader>xb", ":bdelete!<CR>", { desc = "Close buffer" })
map("n", "<leader>b", "<cmd> enew <CR>", { desc = "Open new buffer" })

map("n", "<leader>v", "<C-w>v", { desc = "Split vertical" })
map("n", "<leader>h", "<C-w>s", { desc = "Split horizontal" })
map("n", "<leader>se", "<C-w>=", { desc = "Reset split sizes" })
map("n", "<leader>xs", ":close<CR>", { desc = "Close split" })

map("v", "<", "<gv", { desc = "Indent left" })
map("v", ">", ">gv", { desc = "Indent right" })
map("v", "p", '"_dP', { desc = "Paste without yanking underlying text" })

map("n", "gl", "`.", { desc = "Jump to the last change in the file" })

-- Keep the cursor centred when paging
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")
map("n", "<C-f>", "<C-f>zz")
map("n", "<C-b>", "<C-b>zz")

map({ "n", "v" }, "<C-up>", "<C-y>", { desc = "Move screen up one line" })
map({ "n", "v" }, "<C-down>", "<C-e>", { desc = "Move screen down one line" })

map("n", "<leader>w", function()
	vim.o.wrap = not vim.o.wrap
end, { desc = "Toggle line wrapping" })
