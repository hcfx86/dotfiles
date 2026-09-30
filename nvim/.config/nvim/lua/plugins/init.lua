require("plugins.navigation")
require("plugins.tmux")
require("plugins.ui")
require("plugins.formatting")
require("plugins.linting")
require("plugins.debugging")
require("plugins.ai")

-- After plugins.navigation: the LSP keymaps come from fzf-lua.
require("plugins.lsp")
