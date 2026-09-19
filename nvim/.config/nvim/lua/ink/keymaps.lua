vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

vim.keymap.set("n", "<leader>sn", "<cmd>noautocmd w<cr>", { desc = "Save without formatting" })

vim.keymap.set("n", "x", '"_x', { desc = "Remove character under cursor without clipboard" })

vim.keymap.set("n", "n", "nzzzv", { desc = "Find next occurrence of search" })
vim.keymap.set("n", "N", "Nzzzv", { desc = "Find previous occurrence of search" })

vim.keymap.set("n", "<Tab>", "<cmd>bnext<cr>", { desc = "Switch to next buffer" })
vim.keymap.set("n", "<S-Tab>", "<cmd>bprev<cr>", { desc = "Switch to previous buffer" })
-- `confirm`, not `!`: the bang discarded unsaved changes without a word. This
-- still closes in one keystroke when the buffer is clean, and prompts when it
-- isn't.
vim.keymap.set("n", "<leader>xb", "<cmd>confirm bdelete<cr>", { desc = "Close buffer" })
vim.keymap.set("n", "<leader>b", "<cmd>enew<cr>", { desc = "Open new buffer" })

vim.keymap.set("n", "<leader>v", "<C-w>v", { desc = "Split vertical" })
vim.keymap.set("n", "<leader>h", "<C-w>s", { desc = "Split horizontal" })
vim.keymap.set("n", "<leader>se", "<C-w>=", { desc = "Reset split sizes" })
vim.keymap.set("n", "<leader>xs", "<cmd>close<cr>", { desc = "Close split" })

vim.keymap.set("v", "<", "<gv", { desc = "Indent left" })
vim.keymap.set("v", ">", ">gv", { desc = "Indent right" })
vim.keymap.set("v", "p", '"_dP', { desc = "Paste without yanking underlying text" })

vim.keymap.set("n", "gl", "`.", { desc = "Jump to the last change in the file" })

-- Recentre when paging so the cursor doesn't end up at a screen edge
vim.keymap.set("n", "<C-d>", "<C-d>zz", { desc = "Half page down" })
vim.keymap.set("n", "<C-u>", "<C-u>zz", { desc = "Half page up" })
vim.keymap.set("n", "<C-f>", "<C-f>zz", { desc = "Page down" })
vim.keymap.set("n", "<C-b>", "<C-b>zz", { desc = "Page up" })

vim.keymap.set({ "n", "v" }, "<C-up>", "<C-y>", { desc = "Move screen up one line" })
vim.keymap.set({ "n", "v" }, "<C-down>", "<C-e>", { desc = "Move screen down one line" })

vim.keymap.set("n", "<leader>w", function()
	vim.o.wrap = not vim.o.wrap
end, { desc = "Toggle line wrapping" })
