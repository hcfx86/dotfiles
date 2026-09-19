require("plugins.navigation")
require("plugins.tmux")
require("plugins.ui")
require("plugins.formatting")
require("plugins.linting")
require("plugins.debugging")
require("plugins.ai")

-- Last: LSP capabilities come from blink (plugins.ai) and the keymaps from
-- fzf-lua (plugins.navigation), so both have to be loaded by now.
require("plugins.lsp")
