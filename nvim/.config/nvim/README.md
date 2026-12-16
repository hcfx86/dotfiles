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
| `<leader>tm` | Normal | Toggle markdown rendering (conceal)      |
| `gx`         | Normal | Markdown: follow link under cursor       |

Markdown "rendering" is Neovim's own tree-sitter conceal (`conceallevel=2`, on
by default); no plugin. In markdown `gx` opens URLs in the browser and relative
file or directory links in a buffer (resolved from the file's directory). A
`#anchor` jumps to the heading with that GitHub-style slug, in the linked file or
the current one (`[x](#section)`); `<C-o>` jumps back. Elsewhere it is the stock
`gx`.

The winbar (`lua/config/winbar.lua`) shows where the cursor is, since the filename is
already on the tabline and statusline: the enclosing scopes from tree-sitter
(`Foo › bar`; markdown headings and Terraform `resource.type.name` blocks too),
the directory in Oil, and the file's directory (relative to the git root) when
the buffer has no parser or the cursor is at the top level. Quickfix shows its
title and count; help, terminal and other special buffers show nothing. It
refreshes once the cursor has idled for `updatetime`.

## Multiple Cursors (native, Neovim 0.13)

| Keybind         | Mode   | Description                                   |
| --------------- | ------ | --------------------------------------------- |
| `Q`             | Normal | Toggle a cursor here (`1Q` add, `2Q` remove)  |
| `Q`             | Visual | A cursor on each selected line, follow mode on|
| `zq{motion}`    | N/Vis  | A cursor at each target: `zqw`, `zq*`, `zqgn` |
| `<C-LeftMouse>` | Normal | Toggle a cursor at the click                  |
| `q=`            | Normal | Toggle follow mode (motions move all cursors) |
| `<C-l>` / `gQ`  | Normal | Clear cursors / restore the last set          |
| `]C` / `[C`     | Normal | Jump to next / previous cursor                |
| `g<C-a>`        | Normal | Insert 1, 2, 3, … at the cursors              |

All built in, nothing configured; `:h multicursor` has the rest. `zq*gvc`
changes every match of the word under the cursor, and `:g/pat/normal! nQ` or
`:cdo normal! Q` place cursors from a pattern or the quickfix list. `u` undoes
all cursors' edits at once; registers are per cursor, and with
`clipboard=unnamedplus` the joined yank reaches the clipboard on exit. The
statusline shows `N cursors` while any are placed. A buffer reloaded from disk
(`autoread`, e.g. after an agent edit) loses its cursors.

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

`<leader>pf`/`<leader>ps` need `fd` and `ripgrep` on `$PATH` to respect
`.gitignore` (e.g. a Rust project's `target/`); without them fzf-lua falls back
to plain `find`, which ignores `.gitignore` entirely. Debian's `fd-find` package
installs the binary as `fdfind`, which fzf-lua checks for first.

`<F1>` in any picker lists its bindings, grouped by `builtin` (Neovim-side),
`fzf` (query editing) and `action` (what a selection does). Pickers also show
their main actions in a header above the prompt. Both are fzf-lua defaults;
rebind the help with `keymap.builtin`.

In `<leader><space>`, `<c-x>` closes the buffer under the cursor and reloads the
list in place; `<tab>` multi-selects to close several at once.

In a git repo Oil shows two sign columns (`oil-git-status.nvim`) mirroring `git
status --short`: left is the index, right the working tree, so a staged-then-
edited file reads `M` twice and untracked shows `?` on the right
(`A`/`D`/`R`/`C`/`U`/`!` for the rest). The `<leader>pf`, `<leader>gf` and
`<leader>gc` pickers show the same letters via `git_icons`; `<leader>gc` lists
only changed files with a diff preview and stages/unstages with
`<right>`/`<left>` (`<c-x>` resets a hunk).

## Git Integration

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>gk` | Normal | Toggle Git blame for the current line    |

Blame comes from `gitsigns`, which is also what draws the sign column. It is on
by default and rendered on the statusline rather than as virtual text, so
`<leader>gk` is what silences it. `<leader>gc` (fzf-lua `git_status`) covers
staging and unstaging; `gitsigns` handles it at hunk level.

## Autocompletion (blink.cmp)

| Keybind        | Mode    | Description                              |
| -------------- | ------- | ---------------------------------------- |
| `Tab`          | Insert  | Accept selected item / jump snippet stop |
| `S-Tab`        | Insert  | Jump to previous snippet stop            |
| `<C-y>`        | Insert  | Accept selected item                     |
| `<C-n>`/`<C-p>`| Insert  | Select next / previous item              |
| `<C-e>`        | Insert  | Cancel completion                        |
| `<C-k>`        | Insert  | Toggle signature help                    |
| `<C-space>`    | Insert  | Show menu / toggle documentation         |
| `Tab`          | Command | Show and accept cmdline completion       |
| `<leader>e`    | Normal  | Insert emoji (any filetype)              |

`super-tab` preset: `Tab` accepts the selected item, and the top match is
preselected so it needs no arrowing. With no menu open `Tab` falls through to
snippet jumps, then to a literal Tab. `<C-y>` also accepts.

Completion is Blink plus Neovim 0.11+ `vim.snippet`; sources are LSP, path,
snippets and buffer. In `gitcommit`, `markdown` and `text`, `:` followed by a
shortcode suggests emoji; `<leader>e` opens the same list as a picker in any
filetype.

Snippets live in `snippets/<filetype>.json` (VSCode format, keyed by filename):
`go`, `rust`, `c`, `sh`, `zsh`. No `friendly-snippets`, so that directory is the
only source — add a filetype by dropping in a file. Bash goes in `sh.json`,
since both a `.bash` extension and a bash shebang detect as `sh`. `zsh` inherits
`sh.json` via `extended_filetypes`, so `zsh.json` holds only what differs, under
non-colliding prefixes — hence `zshebang`.

Escape a literal `$` as `\$` (`\\$` in JSON) or the body silently fails to
expand; `$@`, `$#`, `$0` and `$(` all need it.

Signature help floats automatically inside a call and tracks the active
parameter, returning when you re-enter insert mode mid-call. Ghost text previews
inline only while the menu is closed, so the two never show the same text.

## LSP & Navigation

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `K`          | Normal | Hover documentation                      |
| `gd`         | Normal | Go to definition (Fzf-Lua)               |
| `gD`         | Normal | Go to declaration                        |
| `grr`        | Normal | Go to references (Fzf-Lua)               |
| `gI`         | Normal | Go to implementation (Fzf-Lua)           |
| `<leader>ss` | Normal | Find symbol in file (Fzf-Lua)            |
| `<leader>sS` | Normal | Find symbol in project (Fzf-Lua)         |
| `<leader>th` | Normal | Toggle Inlay Hints                       |
| `<leader>cc` | Normal | Run the code lens on this line           |

`<leader>ss`, `<leader>sS` and `<leader>th` are buffer-local, appearing only
where a server supports `documentSymbol`/`workspace symbol`/`inlayHint`.
`<leader>sS` re-queries the server per keystroke rather than filtering one dump,
so results stay complete on large projects, and is scoped to the server's root
to keep `~/.cargo`, `~/.rustup` and `GOPATH/pkg/mod` out.

Code lenses are shown for gopls only: `run test` above each `Test`/`Benchmark`,
and `tidy`/`upgrade dependency` in `go.mod`. rust-analyzer's Run/Debug lenses
stay off, since they need client-side handlers Neovim doesn't ship. Instead
rust-analyzer gets on-type formatting: typing `.` at the start of a line indents
a method chain, and `=`, `{`, `(` and friends fix up the surrounding code.

## Linting, Diagnostics & Code Actions

| Keybind      | Mode   | Description                              |
| ------------ | ------ | ---------------------------------------- |
| `<leader>cf` | Normal | Apply quickfix at cursor                 |
| `<leader>l`  | Normal | Trigger linting for current file         |
| `<leader>d`  | Normal | Toggle inline diagnostics                |
| `<leader>cd` | Normal | Copy diagnostic to clipboard             |
| `<leader>cl` | Normal | List diagnostics in file (Fzf-Lua)       |
| `<leader>cL` | Normal | List diagnostics in workspace (Fzf-Lua)  |

`<leader>cl`/`<leader>cL` are global, not buffer-local — nvim-lint produces
diagnostics in buffers no language server attaches to.

`shellcheck` runs from nvim-lint only; `bashls`'s own copy is disabled in
`lsp/bashls.lua`, where it double-reported every finding and replaced `zsh`
diagnostics with "ShellCheck only supports sh/bash/dash/ksh".

Linting runs on `FileType` and `BufWritePost` — not `BufEnter` (fires on every
window switch) or `InsertLeave` (these linters read the on-disk file, so they
would re-report a stale copy). `<leader>l` re-runs on demand.

Go diagnostics come from both gopls (live) and golangci-lint (on save), split so
nothing is reported twice: golangci-lint's `typecheck` and `govet` results are
dropped, since gopls already shows the compiler errors and runs vet's
analyzers, and gopls's `unusedfunc` is off in favour of golangci-lint's
`unused`, which also catches fields and types. `govet` settings in a project's
`.golangci.yml` therefore only take effect in CI. When a package doesn't
compile golangci-lint has nothing else to say, so its findings wait until it
does.

Linters and formatters are not installed by this config — see the repo
[README](../../../README.md)'s Dependencies section for the install commands.

## Formatting

| Keybind      | Mode          | Description                       |
| ------------ | ------------- | --------------------------------- |
| `<leader>mp` | Normal/Visual | Format file or range              |

`.tfvars` detects as `terraform-vars`, not `terraform`, so `terraform-ls` and
`terraform_fmt` are wired to it explicitly. `tflint` is not — it reads variable
definitions through the module.

Go runs `goimports` then `gofumpt` on save, so unused imports (a compile error)
disappear and missing ones are added. gopls roots at `go.work` before `go.mod`,
so a multi-module workspace shares one server, and it also attaches to `go.mod`
and `go.work`.

Indent is 4 spaces, dropping to 2 for `yaml`, `terraform`, `terraform-vars`,
`json` and `toml` to match what their formatters emit on save. A project's
`.editorconfig` overrides both.

## Folding

Folds come from treesitter, or from the language server where it supports
`foldingRange`. A closed fold shows its first line with normal highlighting and
a line count, or the server's own summary where one is provided.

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

Go's `<leader>gdc` offers: debug the current file's package (prompting for
arguments), debug the `Test`/`Fuzz` function under the cursor, debug all of
the package's tests, and attach to a process. All build the package directory,
not the file, so siblings in the same package resolve. A cursor inside a
`t.Run` subtest runs the whole parent test.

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
| `<leader>cs` | Normal        | Pick a live session               |
| `<leader>cp` | Normal        | Switch ACP provider               |
| `<leader>cx` | Normal        | Stop the current generation       |
| `<leader>ce` | Normal        | Add line diagnostics to context   |
| `<leader>cE` | Normal        | Add buffer diagnostics to context |

Diffs are previewed inline. When Neovim is unfocused, `notify-send`
fires on an approval request and when a response finishes; edits the agent makes
to open buffers are reloaded immediately.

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

The model is on the chat panels' statusline (`\m` to change it). The chat
window's winbar starts with the Claude subscription limits (`5h 42% ↻1h20m`,
styled like the statusline's VISUAL-mode chip, red from 80%; Claude only, absent
for Kiro), then the provider (when both bridges are installed), effort (`\t`),
agent mode (`<S-Tab>`) and context usage, with a "working…" marker on the right
while the agent is busy. The other Agentic panels reserve no winbar row at all;
ordinary windows keep the scope breadcrumbs described above. Run
`:checkhealth agentic` if the provider misbehaves.
