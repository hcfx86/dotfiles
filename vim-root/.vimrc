" Minimal Vim config for the root user: a plugin-free subset of
" nvim/.config/nvim's options/keymaps/autocmds, for a similar editing feel on
" `sudo vim`/`su -` without putting Neovim, its plugin manager, or any
" network-fetched plugin onto a system/root account. See README.md for how
" this is installed.
scriptencoding utf-8

set nocompatible
syntax on
filetype plugin indent on

" Built-in scheme that deliberately leaves Normal's background alone (see
" its own comment in $VIMRUNTIME/colors/default.vim) instead of painting one
" - keeps whatever background the terminal already has. No termguicolors:
" that's what was turning the colors into a mess over plain 256-color/SSH
" sessions that don't actually negotiate truecolor.
colorscheme default

" --- Search ---
set ignorecase
set smartcase
set hlsearch
set incsearch

" --- UI ---
set number
set relativenumber
set ruler
set showcmd
set laststatus=2
set cursorline
set scrolloff=4
set sidescrolloff=8
set numberwidth=2
set wildmenu
set wildmode=longest:full,full
" No signcolumn: nothing here ever places a sign (no LSP/linter/gitsigns),
" so it'd just be a permanently-empty gutter - and the default colorscheme
" leaves SignColumn at Vim's hardcoded fallback (a bright ctermbg=7 block)
" instead of matching Normal, which stands out badly on a dark terminal.
"
" Guarded: vim-tiny and other minimal builds lack this, and this config
" should still load cleanly on whatever `vim` a given box has.
if has('mouse')
	set mouse=a
endif
if has('clipboard')
	set clipboard=unnamedplus
endif

" --- Editing ---
set backspace=indent,eol,start
set linebreak
" A trailing space belongs in this value; :set's own \-escape for that would
" sit at end-of-line, where editorconfig's trim_trailing_whitespace could
" silently eat it, so assign the option directly from a quoted string instead.
let &showbreak = '↪ '
set breakindent
set smartindent
set whichwrap=b,s,<,>,[,],h,l
set iskeyword+=-

" --- Indentation ---
set shiftwidth=4
set tabstop=4
set softtabstop=4
set expandtab

" --- Files ---
set noswapfile
set nowritebackup
set autoread
if has('persistent_undo')
	set undofile
endif

" --- Folding (indent-based: no treesitter here) ---
set foldmethod=indent
set foldlevel=99
set foldenable

" --- Misc ---
set updatetime=250
set timeoutlen=300
set shortmess+=c
set splitbelow
set splitright

let mapleader = ' '
let maplocalleader = '\'

" --- Keymaps (subset of nvim/lua/config/keymaps.lua) ---
nnoremap x "_x
nnoremap n nzzzv
nnoremap N Nzzzv

nnoremap <Tab> :bnext<CR>
nnoremap <S-Tab> :bprev<CR>
nnoremap <leader>xb :confirm bdelete<CR>
nnoremap <leader>b :enew<CR>

nnoremap <leader>v <C-w>v
nnoremap <leader>h <C-w>s
nnoremap <leader>se <C-w>=
nnoremap <leader>xs :close<CR>

xnoremap < <gv
xnoremap > >gv
xnoremap p "_dP

nnoremap gl `.

nnoremap <C-d> <C-d>zz
nnoremap <C-u> <C-u>zz
nnoremap <C-f> <C-f>zz
nnoremap <C-b> <C-b>zz

nnoremap <C-Up> <C-y>
xnoremap <C-Up> <C-y>
nnoremap <C-Down> <C-e>
xnoremap <C-Down> <C-e>

nnoremap <leader>w :set wrap!<CR>

" --- Autocommands (subset of nvim/lua/config/autocmds.lua) ---
augroup ink_root_vimrc
	autocmd!
	" ftplugins set 'formatoptions' per buffer and would put these back.
	autocmd FileType * setlocal formatoptions-=c formatoptions-=r formatoptions-=o

	" Reload the buffer if it changed on disk (e.g. a service rewrote the
	" config you're currently editing).
	autocmd FocusGained,BufEnter,CursorHold * if getcmdwintype() ==# '' | checktime | endif

	" Two-space indent for the formats that assume it.
	autocmd FileType yaml,json,toml setlocal shiftwidth=2 tabstop=2 softtabstop=2

	" Trailing whitespace is a hard line break in markdown - leave it alone there.
	autocmd BufWritePre * if &filetype !=# 'markdown' | let s:pos = getpos('.') | keeppatterns %s/\s\+$//e | call setpos('.', s:pos) | endif
augroup END

" --- File explorer (subset of oil.nvim, via bundled netrw) ---
let g:netrw_banner = 0
" liststyle 3 (tree) makes <CR> on a directory expand it inline instead of
" navigating into it - oil.nvim's own behavior is drill-down, one directory
" per buffer, so stick with the default thin listing where <CR> actually
" enters the directory (and "-" goes back up).
let g:netrw_liststyle = 0
nnoremap <leader>pv :Explore<CR>

" --- Find/grep/buffers (subset of fzf-lua, via built-in :find/:grep/:buffer) ---
" Not fuzzy, but :find's path search and :grep's quickfix list do real work
" with nothing to install - grepprg already defaults to plain `grep` here.
set path+=**
set wildignore+=*/.git/*
nnoremap <leader>pf :find<Space>
nnoremap <leader>ps :grep<Space>
nnoremap <leader><space> :buffer<Space>
augroup ink_root_quickfix
	autocmd!
	autocmd QuickFixCmdPost grep cwindow
augroup END

" --- Format on demand (subset of conform.nvim, via formatprg) ---
" Same shfmt flags as nvim/lua/plugins/formatting.lua. shfmt is in the system
" profile (hosts/workstation/configuration.nix) so root has it; the formatters for
" other filetypes are only in the user's Home Manager profile.
augroup ink_root_formatprg
	autocmd!
	autocmd FileType sh,bash,zsh setlocal formatprg=shfmt\ -i\ 4\ -ci
augroup END
nnoremap <leader>mp gggqG
xnoremap <leader>mp gq

" --- Completion polish (subset of blink.cmp) ---
" <C-n>/<C-p> (keyword), <C-x><C-f> (filename), <C-x><C-l> (line) are already
" built-in with no config. omnifunc (<C-x><C-o>) is empty by default; this
" wires up Vim's own bundled syntax-based omni-completion as a weak but
" free stand-in for LSP completion.
augroup ink_root_omnifunc
	autocmd!
	autocmd FileType * if &omnifunc ==# '' | setlocal omnifunc=syntaxcomplete#Complete | endif
augroup END
