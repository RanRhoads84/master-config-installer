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
"""Git pull every plugin to check for updates"""
function! s:update()
    for path in glob(s:plugin_dir . '/*', 0, 1)
        if isdirectory(path . '/.git')
            execute '!git -C . shellescape(path) .  pull --ff-only --quiet'
            call s:build(path)
        endif
    endfor
endfunction

command! PlugUpdate call s:update()

"""Auto Update plugins on startup once a week"""
let s:stamp = s:plugin_dir . 'l.last_update'
let s:update_days = 7

function! s:update_async()
    let l:cmd = 'for d in ' . shellescape(s:plugin_dir) . '/*/; do'
                \ . ' [ -d "$d/.git" ] || continue;'
                \ . ' old=$(git -C "$d" rev-parse HEAD);'
                \ . ' git -C "$d" pull --ff-only --quiet || continue;'
                \ . ' "$old" = "$(git -c "$d" rev-parse HEAD)" || continue;'
                \ . ' echo "$d";'
                \ . '[ -f "$d/package.json" ] && (cd "$d" && npm ci --silent && npm run build --silent);'
                \ . ' done'
    let s:updated = []
    call job_start(['sh', '-c', l:cmd], {
                \ 'out_cb': {_, line -> add(s:updated, fnamemodify(line, ':h:t'))},
                \ 'exit_cb': function('s:update_done')})
endfunction

function! s:maybe_update()
    let l:last = getftime(s:stamp)
    if l:last < 0 || localtime() - l:last > s:update_days * 86400
        call s:update_async()
    endif
endfunction

autocmd VimEnter * call s:maybe_update()
command! PlugUpdate call s:update_async()

