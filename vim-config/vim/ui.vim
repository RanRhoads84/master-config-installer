"""""""""""""""""""""""""""""""""""""
" UI configs
" NerdTREE
" Airline
" Hexokinase
""""""""""""""""""""""""""""""""""""""

" Automatically open Startify and NERDTree when opening Vim without arguments
autocmd VimEnter * if argc() == 0 | Startify | NERDTree | wincmd w | endif

" Start NERDTree when Vim is started without file arguments.
"autocmd StdinReadPre * let s:std_in=1
"autocmd VimEnter * if argc() == 0 && !exists('s:std_in') | NERDTree | endif

" If another buffer tries to replace NERDTree, put it in the other window, and bring back NERDTree.
autocmd BufEnter * if winnr() == winnr('h') && bufname('#') =~ 'NERD_tree_\d\+' && bufname('%') !~ 'NERD_tree_\d\+' && winnr('$') > 1 |
    \ let buf=bufnr() | buffer# | execute "normal! \<C-W>w" | execute 'buffer'.buf | endif

" NerdTREE Git addon
let g:NERDTreeGitStatusIndicatorMapCustom = {
            \ 'Modified'  :'✹',
            \ 'Staged'    :'✚',
            \ 'Untracked' :'✭',
            \ 'Renamed'   :'➜',
            \ 'Unmerged'  :'═',
            \ 'Deleted'   :'✖',
            \ 'Dirty'     :'✗',
            \ 'Ignored'   :'☒',
            \ 'Clean'     :'✔︎',
            \ 'Unknown'   :'?',
            \ }
let g:NERDTreeGitStatusUseNerdFonts = 1 " you should install nerdfonts by yourself. default: 0
let g:NERDTreeGitStatusShowIgnored = 1 " a heavy feature may cost much more time. default: 0
let g:NERDTreeGitStatusUntrackedFilesMode = 'all' " a heavy feature too. default: normal

" Airline configs
" let g:airline_themes='onedark'
let g:airline_powerline_fonts = 1
"let g:airline_section_b = '%{getcwd()}' " in section B of the status line display the CWD

" TABLINE of airline plugin
let g:airline#extensions#tabline#enabled = 1                    " enable airline tabline
let g:airline#extensions#tabline#formatter = 'jsformatter'
let g:airline#extensions#tabline#show_close_button = 0          " remove 'X' at the end of the tabline
let g:airline#extensions#tabline#tabs_label = ''                " can put text here like BUFFERS to denote buffers (I clear it so nothing is shown)
let g:airline#extensions#tabline#buffers_label = ''             " can put text here like TABS to denote tabs (I clear it so nothing is shown)
let g:airline#extensions#tabline#fnamemod = ':t'                " disable file paths in the tab
let g:airline#extensions#tabline#show_tab_count = 1             " dont show tab numbers on the right
let g:airline#extensions#tabline#show_buffers = 1               " dont show buffers in the tabline
let g:airline#extensions#tabline#tab_min_count = 2              " minimum of 2 tabs needed to display the tabline
let g:airline#extensions#tabline#show_splits = 1                " disables the buffer name that displays on the right of the tabline
let g:airline#extensions#tabline#show_tab_nr = 1                " disable tab numbers
let g:airline#extensions#tabline#show_tab_type = 1              " disables the weird orange arrow on the tabline
" Git changes/status display on airline
let g:airline#extentions#branch#enabled = 1                     " Enable Gitbranch
let g:airline#extentions#hunks#enabled = 1                      " Enable Git hunks
let g:airline#extentions#hunks#hunk_symbols = ['+', '~', '-']   " Enable hunks symbols



" Hexokinase - Displays displayed hexcolors in the gutter
" vim-hexokinase / Run `make hexokinase` in project root.
" Vim default
let g:Hexokinase_highlighters = [ 'sign_column' ]

" All possible highlighters
"let g:Hexokinase_highlighters = [
"\   'virtual',
"\   'sign_column',
"\   'background',
"\   'backgroundfull',
"\   'foreground',
"\   'foregroundfull'
"\ ]

" Patterns to match for all filetypes
" Can be a comma separated string or a list of strings
" Default value:
let g:Hexokinase_optInPatterns = 'full_hex,rgb,rgba,hsl,hsla,colour_names'

" All possible values
let g:Hexokinase_optInPatterns = [
\     'full_hex',
\     'triple_hex',
\     'rgb',
\     'rgba',
\ ]

" Filetype specific patterns to match
" entry value must be comma seperated list
let g:Hexokinase_ftOptInPatterns = {
\     'css': 'full_hex,rgb,rgba,hsl,hsla,colour_names',
\     'html': 'full_hex,rgb,rgba,hsl,hsla,colour_names'
\ }
