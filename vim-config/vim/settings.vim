" Global options file for Vim.

set encoding=UTF-8

"""Highlight trailing whitespace"""
highlight TrailingWhitespace ctermbg=red guibg=#FF0000
match TrailingWhitespace /\s\+$/

augroup trailing_ws
    autocmd!
    autocmd ColorScheme * highlight TrailingWhitespace ctermbg=red guibg=#FF0000
    autocmd VimEnter,WinEnter,BufWinEnter * match TrailingWhitespace /\s\+$/
    autocmd InsertEnter * match none
    autocmd InsertLeave * match TrailingWhitespace /\s\+$/
augroup END

"""Inbuilt Autocomplete"""
"set autocomplete
"set complete=.^5,w^5,b^5,u^5,o^5,kspell^5
"set completeopt=popup, noselect, fuzzy, nearest
"set pumheight=10
"
"inoremap <silent><expr> <Tab>   pumvisible() ? "\<C-n>" : "\<Tab>"
"inoremap <silent><expr> <S-Tab> pumvisible() ? "\<C-p>" : "\<S-Tab>"

"""Highlight on yank"""

let g:hlyank_hlgroup = 'IncSearch'          " highlight group
let g:hlyank_duration = 300                 " Milliseconds"
let g:hlyank_invisual = v:true              " Highlights in visual mode
"let g:hlyank_
"let g:hlyank_

" AutoPairs Config  jiangmiao/auto-pairs
" Default pairs — extend or trim as needed
let g:AutoPairs = {'(': ')', '[': ']', '{': '}', "'": "'", '"': '"', '`': '`'}
" Jump out of a closing pair with <M-n>
let g:AutoPairsShortcutJump = '<M-n>'
" Toggle auto-pairs on/off with <M-p>
let g:AutoPairsShortcutToggle = '<M-p>'
" Fast-wrap the next expression into a pair with <M-e>
let g:AutoPairsShortcutFastWrap = '<M-e>'
" Don't use fly mode — it can feel surprising in practice
let g:AutoPairsFlyMode = 0
" Keep cursor centred after opening-pair <CR> expansion
let g:AutoPairsCenterLine = 1

filetype plugin indent on
set nocompatible
set showmatch
syntax enable

" CoC Code Formatting Options
" Format on Save
autocmd BufWritePre * if &filetype != 'vim' | try | call CocAction('format') | catch | endtry | endif
" Line numbers
set number
set relativenumber

" Indentation and tabs
set smartindent
set tabstop=2
set shiftwidth=2
set softtabstop=2
set autoindent
set expandtab

" Indent Guide
" https://github.com/preservim/vim-indent-guides
let g:indent_guides_enable_on_vim_startup = 1
let g:indent_guides_guide_size = 1
set ts=4 sw=4 et

" Search
set ignorecase
set smartcase
set incsearch

" Backspace behavior
" set backspace=indent,eol,start

" Split window behavior
set splitbelow
set splitright

" Keep cursor 8 lines from top/bottom
set scrolloff=16

" Cursor responsiveness
set updatetime=50
set laststatus=2

" Enable all Python highlighting features
let g:python_highlight_all = 1

" Builtin Snippet puller
" nnoremap <key-sequence> :-1read $HOME/.config/vim/snippets/snippetfile.whatever<CR>AnyKeyStrokesAfterEnter

" Built in fuzzy file finding w/ tab completion
set path+=**
" Enables tabing through a vim menu
set wildmenu
set wildmode=longest:full,full

" Webdev Icons
let g:webdevicons_enable = 1
let g:webdevicons_enable_nerdtree = 1
let g:webdevicons_conceal_nerdtree_brackets = 1
let g:webdevicons_enable_airline_tabline = 1
let g:webdevicons_enable_airline_statusline = 1
let g:webdevicons_enable_startify = 1

" Force extra padding in NERDTree so that the filetype icons line up vertically
let g:WebDevIconsNerdTreeGitPluginForceVAlign = 1
set termguicolors       " enable true colors support

set background=dark
" Override theme colors
augroup color_overrides
  autocmd!
  autocmd ColorScheme * highlight Normal       guibg=#000000 ctermbg=0
  autocmd ColorScheme * highlight NormalNC     guibg=#000000 ctermbg=0
  autocmd ColorScheme * highlight SignColumn   guibg=#000000 ctermbg=0
  autocmd ColorScheme * highlight LineNr       guibg=#000000 ctermbg=0
  autocmd ColorScheme * highlight FoldColumn   guibg=#000000 ctermbg=0
  autocmd ColorScheme * highlight EndOfBuffer  guibg=#000000 ctermbg=0
augroup END

" Set ColorScheme here
colorscheme codedark
" colorscheme ayu
" colorscheme jellybeans
" colorscheme ghdark
" colorscheme darkdevel
" colorscheme wildcharm
" colorscheme sunburst

" Visual Studio Code Dark+ colorscheme options (codedark)
" If you don't like many colors and prefer the conservative style of the standard Visual Studio
"let g:codedark_conservative=0
"" If you like the new dark modern colors (Needs feedback!)
"let g:codedark_modern=1
"" Activates italicized comments (make sure your terminal supports italics)
"let g:codedark_italics=1
"" Make the background transparent
"let g:codedark_transparent=1
"" If you have vim-airline, you can also enable the provided theme
"let g:airline_theme = 'codedark'

""" Ayu colorscheme options
""" defaults to 0.
"let g:ayu_italic_comment = 1
"
"" defaults to 0. If set to 1,
"" SignColumn and FoldColumn will have a higher contrast instead of using the Normal background
"let g:ayu_sign_contrast = 1
"
"" defaults to 0. If set to 1, enables extended palette.
"" Adds more colors to some highlights (function keyword, loops, conditionals, imports)
"let g:ayu_extended_palette = 1
""let g:ayucolor="mirage" " for mirage version of theme
"let g:ayucolor="dark"   " for dark version of theme
"" NOTE: g:ayucolor will default to 'dark' when not set.

"" Jellybeans colorscheme options
"" https://github.com/nanotech/jellybeans.vim
"let g:jellybeans_use_term_italics = 1
"let g:jellybeans_overrides = {
"\    'Todo': { 'guifg': '303030', 'guibg': '000000',
"\              'ctermfg': 'Black', 'ctermbg': 'Yellow',
"\              'attr': 'bold' },
"\    'Comment': { 'guifg': 'cccccc' },
"\}
"
