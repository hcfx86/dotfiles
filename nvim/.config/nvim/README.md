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
| `<leader>gc`     | Normal | Fuzzy find changed Git files (status)|
| `<leader>f`      | N/X/O  | Jump to label                        |

`<leader>pf`/`<leader>ps` need `fd` and `ripgrep` on `$PATH` to respect
`.gitignore` (e.g. a Rust project's `target/`); without them fzf-lua falls
back to plain `find`, which ignores `.gitignore` entirely. On Debian:
`sudo apt install ripgrep fd-find` (fd's binary installs as `fdfind`, which
fzf-lua checks for first).

`<F1>` inside any fzf-lua picker toggles a help window listing every binding
available in it, grouped by `builtin` (Neovim-side), `fzf` (query-line editing)
and `action` (what the picker does with a selection) — the equivalent of
which-key for pickers. Pickers also print their most notable actions in a header
line above the prompt, so `<leader><space>` always shows `:: <ctrl-x> to close`.
Both are fzf-lua defaults; nothing here configures them. To move the help off
`<F1>`, set `keymap.builtin` in the `fzf.setup()` call.

So in the `<leader><space>` buffer picker, `<c-x>` closes the buffer under the
cursor and the list reloads in place, letting several go in one visit; `<tab>`
multi-selects first if you want them closed in a single stroke.

In a git repo, Oil shows two sign columns (`oil-git-status.nvim`) mirroring
`git status --short`: the left column is the index (staged), the right is the
working tree. So a staged-then-edited file reads `M` on the left and `M` on the
right, untracked files show `?` on the right, and `A`/`D`/`R`/`C`/`U`/`!`
distinguish added, deleted, renamed, copied, unmerged (conflict), and ignored.
Columns stay blank outside a git repo. The `<leader>pf`, `<leader>gf` and
`<leader>gc` fzf-lua pickers show the same single-letter status per row via
`git_icons`; `<leader>gc` (`git_status`) lists only changed files with a diff
preview and stages/unstages with `<right>`/`<left>` (`<c-x>` resets a hunk).

## Git Integration

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>gk` | Normal | Toggle Git blame for the current line    |

Blame comes from `gitsigns`, which is also what draws the sign column. It is on
by default and rendered on the statusline rather than as virtual text, so
`<leader>gk` is what silences it. `<leader>gc` (fzf-lua `git_status`) covers
staging and unstaging; `gitsigns` handles it at hunk level.

## Autocompletion (blink.cmp)

| Keybind     | Mode    | Description                                |
| ----------- | ------- | ------------------------------------------ |
| `Tab`       | Insert  | Accept selected item / jump snippet stop   |
| `S-Tab`     | Insert  | Jump to previous snippet stop              |
| `<C-y>`     | Insert  | Accept selected item                       |
| `<C-n>/<C-p>`| Insert | Select next / previous item                |
| `<C-e>`     | Insert  | Cancel completion                          |
| `<C-k>`     | Insert  | Toggle signature help                      |
| `<C-space>` | Insert  | Show menu / toggle documentation           |
| `Tab`       | Command | Show and accept cmdline completion         |
| `<leader>e` | Normal  | Insert emoji (any filetype)                |

Blink uses the `super-tab` preset, so `Tab` accepts the selected item. The
first item is preselected but not written into the buffer until accepted, so
`Tab` takes the top match without arrowing to it. With no menu open `Tab`
falls through to snippet jumping, and then to a literal Tab, so indentation
is unaffected. `<C-y>` is kept from the previous `default` preset as a
second accept key.

Completion is handled natively via Blink and Neovim 0.11+ built-in
`vim.snippet`. Sources are LSP, path, snippets and buffer. In `gitcommit`,
`markdown` and `text` files, typing `:` followed by a shortcode (e.g.
`:fire:`) also suggests emoji to insert; `<leader>e` opens an fzf-lua picker
over the same emoji list and inserts the pick at the cursor, in any
filetype.

Snippets live in `snippets/<filetype>.json` in VSCode format, keyed by the
filename: `go`, `rust`, `c`, `sh` and `zsh` so far. There is no
`friendly-snippets` install, so that directory is the only place they come
from — adding a filetype is just dropping in a new JSON file, no config
change. Note `bash.json` would never match anything: both a `.bash`
extension and a bash shebang resolve to filetype `sh`, so bash snippets go
in `sh.json`. `zsh` additionally inherits everything in `sh.json` via
`extended_filetypes`, so only genuinely zsh-specific bodies belong in
`zsh.json`, under prefixes that do not collide with the inherited `sh` ones —
hence `zshebang` for the zsh shebang, since `shebang` already arrives from
`sh.json`.

A literal `$` in a snippet body must be escaped as `\$` (written `\\$` in
JSON), otherwise the body silently fails to expand — `$@`, `$#`, `$0` and
`$(` in shell snippets all need it.

Signature help is automatic: inside a function call, Blink floats the
signature and highlights the parameter the cursor sits on, following it as
you move through the argument list. It reappears on re-entering insert mode
in a call that is already half-typed. Ghost text previews the selected
completion inline only while the menu is closed, so the two never show the
same text at once.

## LSP & Navigation

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `K`          | Normal | Hover documentation                      |
| `gd`         | Normal | Go to definition (Fzf-Lua)               |
| `gD`         | Normal | Go to declaration                        |
| `gr`         | Normal | Go to references (Fzf-Lua)               |
| `gI`         | Normal | Go to implementation (Fzf-Lua)           |
| `<leader>ss` | Normal | Find symbol in file (Fzf-Lua)            |
| `<leader>sS` | Normal | Find symbol in project (Fzf-Lua)         |
| `<leader>th` | Normal | Toggle Inlay Hints                       |

`<leader>ss`, `<leader>sS` and `<leader>th` are buffer-local and only appear
where a server supporting `documentSymbol`/`workspace symbol`/`inlayHint` has
attached. `<leader>sS` sends each keystroke to the server as a fresh query
rather than filtering a single dump, so the results stay complete on large
projects, and it only lists symbols under the attached server's root, so
dependency caches such as `~/.cargo`, `~/.rustup` or `GOPATH/pkg/mod` stay out
of the way.

## Linting, Diagnostics & Code Actions

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>cf` | Normal | Apply quickfix at cursor                 |
| `<leader>l`  | Normal | Trigger linting for current file         |
| `<leader>d`  | Normal | Toggle inline diagnostics                |
| `<leader>cd` | Normal | Copy diagnostic to clipboard             |
| `<leader>cl` | Normal | List diagnostics in file (Fzf-Lua)       |
| `<leader>cL` | Normal | List diagnostics in workspace (Fzf-Lua)  |

`<leader>cl`/`<leader>cL` are global, not buffer-local: nvim-lint is a
diagnostic producer too, so they work in buffers where no language server ever
attaches.

`shellcheck` runs from nvim-lint only. `bashls` ships its own shellcheck
integration, which is switched off in `lsp/bashls.lua` — left on it reported
every finding twice, and on `zsh` buffers it replaced them with a single
"ShellCheck only supports sh/bash/dash/ksh" error.

Linting runs automatically on `FileType` and `BufWritePost` — once when a file is
opened and again each time it is saved. It deliberately does not run on
`BufEnter` (which fires on every window switch, forking the linter each time) or
on `InsertLeave` (nvim-lint passes these linters a file path, so before a write
they only re-report the stale on-disk copy). `<leader>l` re-runs them on demand.

Linters and formatters are not installed by this config. On macOS,
`brew install stylua markdownlint-cli2 prettierd yamlfmt shfmt ruff luacheck
shellcheck tflint`; `gofumpt` and `golangci-lint` come from `go install`, while
`rustfmt` and `terraform fmt` ship with their own toolchains.

## Formatting

| Keybind      | Mode          | Description                       |
| ------------ | ------------- | --------------------------------- |
| `<leader>mp` | Normal/Visual | Format file or range              |

`.tfvars` files detect as `terraform-vars`, a separate filetype from
`terraform` — so `terraform-ls` and `terraform_fmt` are both wired to it
explicitly. `tflint` is not: it reads variable definitions through the module,
not as standalone files.

Indentation is 4 spaces globally, dropping to 2 for `yaml`, `terraform`,
`terraform-vars`, `json` and `toml` — the formatters for those rewrite them at 2
on save, so typing at 4 only to watch the file snap back is noise. A project's
`.editorconfig` still overrides both: it applies on `BufRead`, which runs after
the `FileType` autocmd that sets this.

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

Install the bridges with `npm i -g @agentclientprotocol/claude-agent-acp` and
`curl -fsSL https://cli.kiro.dev/install | bash` respectively.

| Keybind      | Mode          | Description                       |
| ------------ | ------------- | --------------------------------- |
| `<leader>a`  | Normal/Visual | Toggle Agentic chat               |
| `<leader>ca` | Normal/Visual | Add selection or file to context  |
| `<leader>cn` | Normal        | Start a new session               |
| `<leader>cr` | Normal        | Restore a previous session        |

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
or the reverse. `\l` lists only the sessions live in this Neovim instance;
`<leader>cr` is the one that reaches sessions persisted for this directory, so
it's what recovers work after a restart. It asks the provider for that list over
ACP, which kiro-cli does not support as of 2.22.1 (it does support loading a
session by id) — there, get the id from `kiro-cli chat --list-sessions` and pass
it to `require("agentic").restore_session_by_id()`.

The model and agent mode in use are shown on the statusline of the chat panels
(`\m` to change the model, `<S-Tab>` the mode). Run `:checkhealth agentic` if the
provider misbehaves.
