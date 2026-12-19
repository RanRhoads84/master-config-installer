#!/usr/bin/env bash

# ============================================================================
# NAVIGATION
# ============================================================================
alias ..='cd ..'
alias ...='cd ../..'
alias ....='cd ../../..'
alias -- -='cd -'

# ============================================================================
# LS VARIANTS
# ============================================================================

# ============================================================================
# Eza Arrays for ALIASES
# ============================================================================
#
# Bash Arrays for eza flags and ignore patterns to avoid repetition in ALIASES
# Order of arrays matters, Git>OPTS>IGNORE, as the flags are passed to eza in that order.
#
# "${EZA_GIT[@]}" "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}"

# Eza Git Flags
EZA_GIT=(
    --git
    --git-repos-no-status
)
# Eza Options
EZA_OPTS=(
    --long
    --all
    --classify=always
    --icons=always
    --color=always
    --header
    --group-directories-first
    --time-style='+%m/%d/%y %I:%M %p'
    -I
)
# Ignore common files that are not useful to see in the output of eza
EZA_IGNORE=('*.pyc|*.o|*.swp|*.class|*.DS_Store|*.egg-info|__pycache__')

# --sort=Ext will only sort file extentions thereby leaving your .folders to be sorted by name
if command -v eza >/dev/null 2>&1; then
    alias l='eza  "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}"'
    alias ls='eza --sort=Ext "${EZA_GIT[@]}" "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}" | less -r'
    alias la='eza --sort=Ext "${EZA_GIT[@]}" "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}"'
    alias lt='eza -T --sort=Ext --level=2 --git --git-ignore "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}" | less -r'
    alias ltt='eza -T --sort=Ext --level=3 --git --git-ignore "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}" |less -r'
    alias L='eza -la --sort=modified --reverse | less -R'
    alias ll='eza "${EZA_GIT[@]}" "${EZA_OPTS[@]}" "${EZA_IGNORE[@]}" | less -r'
elif command -v exa >/dev/null 2>&1; then
    alias l='exa -l --color=always --group-directories-first'
    alias ls='exa -a --icons --group-directories-first'
    alias ll='exa -la --icons --group-directories-first'
    alias la='exa -la --icons --group-directories-first'
    alias lt='exa --tree --level=2 --icons'
    alias lh='exa -la --sort=modified --reverse'
else
    alias l='ls -lF'
    alias ll='ls -lahX'
    alias ls='ls -lahX | less -R'
    alias la='ls -A'
    alias lt='tree -L 2'
    alias lh='ls -lath'
fi

# ============================================================================
# FILE OPERATIONS
# ============================================================================
alias cp='cp -iv'
alias mv='mv -iv'
alias rm='rm -Iv'
alias mkdir='mkdir -p'

# ============================================================================
# DIRECTORY SHORTCUTS
# ============================================================================
alias gvim='cd ~/.config/vim'
alias gbash='cd ~/.config/bash'
alias gconfig='cd ~/.config'
alias gdown='cd ~/Downloads'
alias gdoc='cd ~/Documents'
alias gvid='cd ~/Videos'

# ============================================================================
# SYSTEM INFO
# ============================================================================

# Disk usage
alias biggest='du -h --max-depth=1 | sort -h'
# dysk - List disks under 15 TB / Sort by free space ascending / -c columns
alias df="dysk -f 'free < 15 T' -s free-d -c fs,type,used,use,free,size,free_percent,label"
#alias df='df -h'
#alias du='du -h'
alias free='free -h'
#alias ps='ps auxf'
#alias top='btop || htop || top'
alias mem='free -h && echo && ps aux | head -1 && ps aux | sort -rnk 4 | head -5'
alias cpu='ps aux | head -1 && ps aux | sort -rnk 3 | head -5'

# ============================================================================
# NETWORK
# ============================================================================
alias myip="myip" # Runs the myip function from the functions file to display your internal and external IP
alias ports='ss -tulanp'
alias listening='lsof -P -i -n'

# ============================================================================
# GIT
# ============================================================================
alias g='git'
alias gs='git status -sb'
alias gaa='git add'
alias ga='git add -A'
alias gcm='git commit'
alias gc='git commit -m'
alias gp='git push'
alias gpu='git push -u origin main'
alias gpl='git pull'
alias gco='git checkout'
alias gb='git branch'
alias gd='git diff'
alias gl='git log --oneline --graph --decorate'
alias gclone='git clone'

# ============================================================================
# EDITORS AND CONFIG
# ============================================================================

# Config files
alias bashrc='${EDITOR} ~/.bashrc'
alias bashlocal='${EDITOR} ~/.bashrc.local'
alias vimrc='${EDITOR} ~/.config/vim/vimrc'
alias config-bash='${EDITOR} ~/.config/bash .'
alias reload-bash='source ~/.bashrc && echo "Reloaded .bashrc"'

# ============================================================================
# UTILITIES
# ============================================================================

# Python
alias py='uv run'

# Python is Python3 and Maybe pip too...
alias python="python3"
# alias pip="pip3"

# Paging for shelp()
#alias shelp='shelp | less -R'

# Terminal shortcuts
alias x='exit'
alias c='clear'
alias h='history'
alias j='jobs -l'
alias which='type -a'
alias now='date +"%Y-%m-%d %T"'
alias week='date +%V'

# File search and grep
alias grep='grep --color=auto'

# Process management
alias k9='kill -9'
alias killall='killall -v'

# Misc
alias ff='fastfetch || neofetch'

# Codeburn - Token Dashboard
alias codeburn='npx codeburn'
