" Root's Vim: a plugin-free subset of nvim/.config/nvim, so `sudo vim` feels
" similar without Neovim or fetched plugins on the root account. Linked by
" hosts/workstation/configuration.nix.
scriptencoding utf-8

set nocompatible
syntax on
filetype plugin indent on

" Leaves Normal's background to the terminal. No termguicolors: SSH and
" 256-color terminals often don't support truecolor.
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
" No signcolumn: nothing places signs here, and default's SignColumn is a
" bright block on a dark terminal.

" Minimal builds like vim-tiny lack these.
if has('mouse')
	set mouse=a
endif
if has('clipboard')
	set clipboard=unnamedplus
endif

" --- Editing ---
set backspace=indent,eol,start
set linebreak
" let, not :set: the escaped trailing space would be trimmed by editorconfig.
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

" --- Folding ---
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

	autocmd FocusGained,BufEnter,CursorHold * if getcmdwintype() ==# '' | checktime | endif

	autocmd FileType yaml,json,toml setlocal shiftwidth=2 tabstop=2 softtabstop=2

	" Trailing spaces are a hard line break in markdown.
	autocmd BufWritePre * if &filetype !=# 'markdown' | let s:pos = getpos('.') | keeppatterns %s/\s\+$//e | call setpos('.', s:pos) | endif
augroup END

" --- File explorer (netrw for oil.nvim) ---
let g:netrw_banner = 0
" Thin listing: <CR> enters a directory, as in oil.nvim, instead of expanding
" it as a tree.
let g:netrw_liststyle = 0
nnoremap <leader>pv :Explore<CR>

" --- Find/grep/buffers (built-ins for fzf-lua) ---
set path+=**
set wildignore+=*/.git/*
nnoremap <leader>pf :find<Space>
nnoremap <leader>ps :grep<Space>
nnoremap <leader><space> :buffer<Space>
augroup ink_root_quickfix
	autocmd!
	autocmd QuickFixCmdPost grep cwindow
augroup END

" --- Format on demand (formatprg for conform.nvim) ---
" Same shfmt flags as nvim/lua/plugins/formatting.lua. shfmt is in the system
" profile so root has it; other formatters are only in the user's Home Manager config.
augroup ink_root_formatprg
	autocmd!
	autocmd FileType sh,bash,zsh setlocal formatprg=shfmt\ -i\ 4\ -ci
augroup END
nnoremap <leader>mp gggqG
xnoremap <leader>mp gq

" --- Completion (for blink.cmp) ---
" Syntax-based omni-completion (<C-x><C-o>) as a weak stand-in for LSP.
augroup ink_root_omnifunc
	autocmd!
	autocmd FileType * if &omnifunc ==# '' | setlocal omnifunc=syntaxcomplete#Complete | endif
augroup END
