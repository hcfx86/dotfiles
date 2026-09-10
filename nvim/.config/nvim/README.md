# Neovim Configuration

Keybinds reference for window management, file navigation, autocompletion, LSP,
linting, formatting, and AI features. Leader key is `<Space>`. Local leader is `\`.

## General & Window Management

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>sn` | Normal | Save without formatting                  |
| `<leader>w`  | Normal | Toggle line wrapping                     |
| `<leader>tt` | Normal | Alternate light/dark background          |
| `x`          | Normal | Remove char under cursor without yank    |
| `p`          | Visual | Paste without yanking underlying text    |
| `<` / `>`    | Visual | Indent left / right                      |
| `gl`         | Normal | Jump to last change                      |
| `<C-up/down>`| Nor/Vis| Move screen up / down one line           |

## Buffer Management

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<Tab>`      | Normal | Switch to next buffer                    |
| `<S-Tab>`    | Normal | Switch to previous buffer                |
| `<leader>xb` | Normal | Close buffer                             |
| `<leader>b`  | Normal | Open new buffer                          |

## Splits & Navigation (Tmux Integrated)

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>v`  | Normal | Split vertical                           |
| `<leader>h`  | Normal | Split horizontal                         |
| `<leader>xs` | Normal | Close split                              |
| `<leader>se` | Normal | Reset split sizes                        |
| `<S-up>`     | Normal | Move to split above                      |
| `<S-down>`   | Normal | Move to split below                      |
| `<S-left>`   | Normal | Move to split left                       |
| `<S-right>`  | Normal | Move to split right                      |
| `<C-\>`      | Normal | Move to last active split                |
| `<C-Space>`  | Normal | Move to next split                       |

## File Explorer & Fuzzy Finding (Fzf-Lua / Oil)

| Keybind          | Mode   | Description                          |
| ---------------- | ------ | ------------------------------------ |
| `<leader>pv`     | Normal | Open file explorer (Oil)             |
| `<leader>pf`     | Normal | Fuzzy find project files             |
| `<leader>ps`     | Normal | Live grep project text               |
| `<leader><space>`| Normal | Fuzzy find open buffers              |
| `<leader>gf`     | Normal | Fuzzy find tracked Git files         |
| `<leader>f`      | N/X/O  | Jump to label                        |

`<leader>pf`/`<leader>ps` need `fd` and `ripgrep` on `$PATH` to respect
`.gitignore` (e.g. a Rust project's `target/`); without them fzf-lua falls
back to plain `find`, which ignores `.gitignore` entirely. On Debian:
`sudo apt install ripgrep fd-find` (fd's binary installs as `fdfind`, which
fzf-lua checks for first).

## Git Integration

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>gs` | Normal | Open Git status (Fugitive)               |
| `<leader>gk` | Normal | Toggle inline Git blame                  |

## Autocompletion (blink.cmp)

| Keybind     | Mode    | Description                                |
| ----------- | ------- | ------------------------------------------ |
| `Tab`       | Command | Show and accept cmdline completion         |
| `<leader>e` | Normal  | Insert emoji (any filetype)                |

Completion is handled natively via Blink and Neovim 0.11+ built-in
`vim.snippet`. Sources are LSP, path, snippets and buffer. In `gitcommit`,
`markdown` and `text` files, typing `:` followed by a shortcode (e.g.
`:fire:`) also suggests emoji to insert; `<leader>e` opens an fzf-lua picker
over the same emoji list and inserts the pick at the cursor, in any
filetype.

## LSP & Navigation

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `K`          | Normal | Hover documentation                      |
| `gd`         | Normal | Go to definition (Fzf-Lua)               |
| `gD`         | Normal | Go to declaration                        |
| `gr`         | Normal | Go to references (Fzf-Lua)               |
| `gI`         | Normal | Go to implementation (Fzf-Lua)           |
| `<leader>th` | Normal | Toggle Inlay Hints                       |

## Linting, Diagnostics & Code Actions

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>cf` | Normal | Apply quickfix at cursor                 |
| `<leader>l`  | Normal | Trigger linting for current file         |
| `<leader>d`  | Normal | Toggle inline diagnostics                |
| `<leader>cd` | Normal | Copy diagnostic to clipboard             |

Linting runs automatically on `BufEnter`, `BufWritePost`, and `InsertLeave`.

## Formatting

| Keybind      | Mode          | Description                       |
| ------------ | ------------- | --------------------------------- |
| `<leader>mp` | Normal/Visual | Format file or range              |

## Debugging (nvim-dap)

Supports C, C++, Rust (via gdb/rust-gdb) and Go (via delve).

| Keybind       | Mode          | Description                       |
| ------------- | ------------- | --------------------------------- |
| `<leader>gdc` | Normal        | Continue / Launch                 |
| `<leader>gdb` | Normal        | Toggle breakpoint                 |
| `<leader>gdB` | Normal        | Set conditional breakpoint        |
| `<leader>gds` | Normal        | Step over                         |
| `<leader>gdi` | Normal        | Step into                         |
| `<leader>gdo` | Normal        | Step out                          |
| `<leader>gdh` | Normal/Visual | Hover variable under cursor       |
| `<leader>gdS` | Normal        | Show scopes (all variables)       |
| `<leader>gdF` | Normal        | Show call stack frames            |
| `<leader>gdr` | Normal        | Open REPL                         |
| `<leader>gdl` | Normal        | Re-run last debug session         |
| `<leader>gdt` | Normal        | Terminate session                 |

## AI (agentic.nvim)

Chat interface driven over ACP. The provider is detected at startup from what is
installed: `claude-agent-acp` if present, otherwise `kiro-cli` (for workstations
where Kiro is the only sanctioned agent). Neither needs an API key —
authentication is inherited from that agent's own CLI login (`claude /login` or
`kiro-cli login`). `\s` switches provider at runtime when both are installed.

| Keybind      | Mode          | Description                       |
| ------------ | ------------- | --------------------------------- |
| `<leader>a`  | Normal/Visual | Toggle Agentic chat               |
| `<leader>ca` | Normal/Visual | Add selection or file to context  |
| `<leader>cn` | Normal        | Start a new session               |

Inside the chat widget (local leader is `\`):

| Keybind       | Mode   | Description                             |
| ------------- | ------ | --------------------------------------- |
| `<CR>`        | Normal | Submit prompt                           |
| `<C-s>`       | N/I/V  | Submit prompt                           |
| `<S-Tab>`     | N/I/V  | Switch agent mode                       |
| `@`           | Insert | Trigger file picker                     |
| `/`           | Insert | Trigger slash commands                  |
| `<C-v>`       | Insert | Paste image from clipboard              |
| `q`           | Normal | Hide the widget                         |
| `\s`          | Normal | Switch ACP provider                     |
| `\m`          | Normal | Switch model                            |
| `\t`          | Normal | Select thought level                    |
| `\o`          | Normal | Open options modal                      |
| `\l`          | Normal | Pick a live session                     |
| `\[` / `\]`   | Normal | Previous / next session                 |
| `\D`          | Normal | Destroy the current session             |

Sessions are shared with the CLI: start one in the terminal and resume it here,
or the reverse. Run `:checkhealth agentic` if the provider misbehaves.
