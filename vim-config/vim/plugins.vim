" Personal Plugin loader (Stolen from tonybtw)
let s:plugin_dir = expand('~/.config/vim/plugged')

"""Build Plugins that need to be built"""
function! s:build(path)
    if filereadable(a:path . '/package.json')
        execute '!cd ' . shellescape(a:path) . ' && npm ci --silent && npm run build --silent'
    endif
endfunction

function! s:ensure(repo)
    let name = split(a:repo, '/')[-1]
    let path = s:plugin_dir . '/' . name

    if !isdirectory(path)
        if !isdirectory(s:plugin_dir)
            call mkdir(s:plugin_dir, 'p')
        endif
        execute '!git clone --depth=1 https://github.com/' . a:repo . ' ' . shellescape(path)
        call s:build(path)
    endif
  execute 'set runtimepath+=' . fnameescape(path)
endfunction

"""Auto Update plugins on startup once a week"""
let s:stamp = s:plugin_dir . '/.last_update'
let s:update_days = 7

function! s:update_async()
    let l:cmd = 'for d in ' . shellescape(s:plugin_dir) . '/*/; do'
                \ . ' [ -d "$d/.git" ] || continue;'
                \ . ' old=$(git -C "$d" rev-parse HEAD);'
                \ . ' git -C "$d" pull --ff-only --quiet || continue;'
                \ . ' [ "$old" = "$(git -c "$d" rev-parse HEAD)" ] && continue;'
                \ . ' echo "$d";'
                \ . '[ -f "$d/package.json" ] && (cd "$d" && npm ci --silent && npm run build --silent);'
                \ . ' done'
    let s:updated = []
    call job_start(['sh', '-c', l:cmd], {
                \ 'out_cb': {_, line -> add(s:updated, fnamemodify(line, ':h:t'))},
                \ 'exit_cb': function('s:update_done')})
endfunction

function! s:update_done(job, status)
    call writefile([], s:stamp)
    if !empty(s:updated)
        echom 'Updated plugins: ' . join(s:updated, ', ')
        if exists(':CocRestart')
            CocRestart
        endif
    endif
endfunction

function! s:maybe_update()
    let l:last = getftime(s:stamp)
    if l:last < 0 || localtime() - l:last > s:update_days * 86400
        call s:update_async()
    endif
endfunction

augroup plug_autoupdate
    autocmd!
    autocmd VimEnter * call s:maybe_update()
augroup END

"""Run Update manually with :UpdatePlugins"""
command! PlugUpdate call s:update_async()

" To load plugins, call s:ensure('username/repo') where username is the github
" username and repo is the repo name. For example, to load the vim-airline
" plugin, you would call s:ensure('vim-airline/vim-airline').

""""""" Plugins I host on my own github account

" Inline Markdown Rendering (Built with Claude Code)
call s:ensure('RanRhoads84/vim-mdrender')

" Displays hex colors in the editor (Original has been abandoned, this is a fork) - Requires golang to be installed for the build step
call s:ensure('RanRhoads84/vim-hexokinase')

" Spell checking plugin for coc.nvim forked from coc-cspell, but with less bloat and better performance
call s:ensure('RanRhoads84/coc-cspell-lite')

" color schemes
" https://vimcolorschemes.com
call s:ensure('nanotech/jellybeans.vim')
call s:ensure('Luxed/ayu-vim')
call s:ensure('tomasiser/vim-code-dark')
call s:ensure('wojciechkepka/vim-github-dark')
call s:ensure('depuracao/vim-darkdevel')

" fuzzy finder plugin
call s:ensure('junegunn/fzf')
call s:ensure('junegunn/fzf.vim')

" Air/light-line
"call s:ensure('itchyny/lightline.vim')
call s:ensure('vim-airline/vim-airline')
call s:ensure('vim-airline/vim-airline-themes')

" QoL Plugins
call s:ensure('bryanmylee/vim-colorscheme-icons')
call s:ensure('mhinz/vim-startify')

" Nerdtree
call s:ensure('preservim/nerdtree')
call s:ensure('RanRhoads84/nerdtree-git-plugin')
call s:ensure('ryanoasis/vim-devicons')
call s:ensure('tiagofumo/vim-nerdtree-syntax-highlight')


"""""""""""Coding Plugins""""""""""""""
" Git Plugins
call s:ensure('airblade/vim-gitgutter')
call s:ensure('itchyny/vim-gitbranch')
call s:ensure('tpope/vim-fugitive')

" Indent Guides
call s:ensure('preservim/vim-indent-guides')

" Code formatting
" call s:ensure('Chiel92/vim-autoformat')

" Autocomplete / Inline Suggestions
" tpope Copilot Plugin
call s:ensure("github/copilot.vim")
" https://github.com/neoclide/coc.nvim
call s:ensure('neoclide/coc.nvim')

" Quick wrapping
call s:ensure('tpope/vim-surround')

" Auto-close brackets, quotes, etc.
call s:ensure('jiangmiao/auto-pairs')

"""Built-in Plugin loader"""
"Highlight on yank
packadd hlyank
