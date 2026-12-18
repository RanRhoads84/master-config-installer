" Vim Keybinds, Spacebar is the leaderkey!
let mapleader=" "

" Prevent accidental escape from closing the window
nnoremap <Esc> <Nop>

" Navigate open panes
nnoremap <leader><Left>  <C-w>h
nnoremap <leader><Right> <C-w>l
nnoremap <leader><Down>  <C-w>j
nnoremap <leader><Up>    <C-w>k

" Navigate Open buffers
nnoremap <leader>bb :Buffers<CR>
nnoremap <leader>] :bn<CR>       " Next Buffer
nnoremap <leader>[ :bp<CR>       " Previous Buffer
nnoremap <leader>\ :bd<CR>       " Close Current Buffer

" Resize panes
nnoremap <leader>= <C-w>=        " equalize all panes
nnoremap <leader>> <C-w>10+      " wider
nnoremap <leader>< <C-w>10-      " narrower
nnoremap <leader>+ <C-w>10>      " taller
nnoremap <leader>- <C-w>10<      " shorter

" Open netrw (File explorer) with <leader>cd
autocmd VimEnter * nnoremap <leader>cd :Ex<CR>

" Make current file executable
nnoremap <leader>x :!chmod +x %<CR>

" Reload vimrc (adjust path as needed)
nnoremap <leader>rl :source ~/.config/vim/vimrc<CR>

" Source current file
nnoremap <leader><leader> :so<CR>

" Close
nnoremap <leader>q :q<CR>

" Hard Close
nnoremap <leader>qq :q!<CR>

" Save
nnoremap <leader>w :w<CR>

" Save and Close
nnoremap <leader>wq :wq<CR>

" Open/Close NerdTree | Land on currently open file
nnoremap <leader>tt :NERDTreeToggle<CR>
nnoremap <expr> <leader>t g:NERDTree.IsOpen() ? 'NERDTreeClose<CR>' : @% == '' ? ':NERDTree<CR>' : ':NERDTreeFind<CR>'

" Format code with vim-autoformat
nnoremap <leader>fm :Autoformat<CR>

" llama.vim FIM Keybinds


" FZF keymaps (requires Plug 'junegunn/fzf.vim')

" Files
nnoremap <leader>ff :Files<CR>
nnoremap <leader>fo :History<CR>
nnoremap <leader>fb :Buffers<CR>
nnoremap <leader>fq :CList<CR>    " For quickfix list
nnoremap <leader>fh :Helptags<CR>

" Grep current string
nnoremap <leader>fs :Rg <C-r><C-w><CR>

" Grep input string (fzf prompt)
nnoremap <leader>fg :Rg<Space>

" Grep for current file name (without extension)
nnoremap <leader>fc :execute 'Rg ' . expand('%:t:r')<CR>

" Find files in your Vim config
nnoremap <leader>fi :Files ~/.config/vim<CR>

" Coc Plugin
" Show all code actions at cursor (pick from menu)
nmap <leader>ca <Plug>(coc-codeaction-cursor)

" Apply first/preferred fix silently (fastest)
nmap <leader>qf <Plug>(coc-fix-current)
