#!/usr/bin/env bash
# This file is holds user specifc functions

# Color definitions for terminal output
if [[ -t 1 ]]; then # only color when stdout is a terminal
    RED=$(tput setaf 1)
    GREEN=$(tput setaf 2)
    YELLOW=$(tput setaf 3)
    BOLD=$(tput bold)
    RESET=$(tput sgr0)
else
    RED='' GREEN='' YELLOW='' BOLD='' RESET=''
fi

# wake on lan hosts, used by wake().
# Keep your real hosts out of the repo: define the table in ~/.bashrc.local
# (ignored by git), which loads after this file. Format is "name" = "ip mac":
#
#   declare -A users=(
#       ["nas"]="192.168.1.10 aa:bb:cc:dd:ee:ff"
#       ["desktop"]="192.168.1.20 11:22:33:44:55:66"
#   )
declare -gA users=()

# Function list:
#
# mkcd - Create directory and cd into it
# pwd-gen - Generate a random password
# path - Show PATH in readable format
# dirsize - Get size of directory
# hgrep - Search history
# extract - Extract archives
# calc - Quick calculator (python3 preferred, bc fallback)
# backup - Create a timestamped backup of a file or directory
# wake - Wake on LAN for specified users
# gh_sync - Sync forked repositories using GitHub CLI
#

##################################
## Utility functions
##################################

# Create directory and cd into it
mkcd() {
    mkdir -p "$1" && cd "$1"
}

# Generate a random password
pwd-gen() {
    local len="${1:-12}"
    local chars=${2:-'A-Za-z0-9!@#$%^&*()_+=-{}[]|:;,.<>?'}
    LC_ALL=C tr -dc "$chars" </dev/urandom | head -c "$len"

    echo
}

# Show PATH in readable format
path() {
    echo "$PATH" | tr ':' '\n' | nl
}

# Get size of directory
dirsize() {
    du -sh "${1:-.}" 2>/dev/null | awk '{print $1}'
}

# Search history
hgrep() {
    history | grep -i "$1"
}

# Extract archives
extract() {
    if [ -f "$1" ]; then
        case "$1" in
        *.tar.bz2) tar xjf "$1" ;;
        *.tar.gz) tar xzf "$1" ;;
        *.tar.xz) tar xJf "$1" ;;
        *.bz2) bunzip2 "$1" ;;
        *.rar) unrar x "$1" ;;
        *.gz) gunzip "$1" ;;
        *.tar) tar xf "$1" ;;
        *.tbz2) tar xjf "$1" ;;
        *.tgz) tar xzf "$1" ;;
        *.zip) unzip "$1" ;;
        *.Z) uncompress "$1" ;;
        *.7z) 7z x "$1" ;;
        *) echo "'$1' cannot be extracted" ;;
        esac
    else
        echo "'$1' is not a valid file"
    fi
}

# Quick calculator (python3 preferred, bc fallback)
calc() {
    if [ $# -eq 0 ]; then
        echo "Usage: calc <expression>" >&2
        return 1
    fi

    local expr="$*"

    if command_exists python3; then
        python3 - "$expr" <<'PY'
import math
import sys

expr = sys.argv[1]
allowed = {k: getattr(math, k) for k in dir(math) if not k.startswith("_")}
allowed.update({"abs": abs, "round": round})
allowed["__builtins__"] = {}

try:
    print(eval(expr, allowed, {}))
except Exception as exc:
    print(f"calc error: {exc}", file=sys.stderr)
    sys.exit(1)
PY
    elif command_exists bc; then
        printf '%s\n' "$expr" | bc -l
    else
        echo "calc: requires python3 or bc" >&2
        return 1
    fi
}

# Create a timestamped backup of a file or directory
backup() {
    if [ -z "${1:-}" ]; then
        echo "Usage: backup <file>" >&2
        return 1
    fi

    local src="$1"
    if [ ! -e "$src" ]; then
        echo "backup: '$src' not found" >&2
        return 1
    fi

    local ts dest
    ts="$(date +%Y%m%d_%H%M%S)"
    dest="${src}.${ts}.bak"
    cp -a -- "$src" "$dest"
    echo "Backup created: $dest"
}
# wake on lan
# Reads a user name and sends a wake on lan packet to the user's machine if they are in the "users" array.

wake() {
    local ip mac

    [[ -n $1 ]] || {
        echo "Usage: wake <user>" >&2
        return 1
    }

    ((${#users[@]})) || {
        echo "No wake hosts configured; define the 'users' array in ~/.bashrc.local (see bashrc.local.example)" >&2
        return 1
    }

    read -r ip mac <<<"${users[$1]:-}"
    [[ -n $ip ]] || {
        echo "Unknown user: $1" >&2
        return 1
    }

    wakeonlan -i "$ip" "$mac"
}

# Sync forked repositories using GitHub CLI
repo-sync() {
    LIMIT=100

    # Ensure GitHub CLI is installed and authenticated
    if ! command -v gh &>/dev/null; then
        echo "${BOLD}${RED}Error: GitHub CLI (gh) is not installed.${RESET}" >&2
        return 1
    fi

    if ! gh auth status &>/dev/null; then
        echo "${BOLD}${RED}Error: Not logged in to GitHub CLI. Run 'gh auth login' first.${RESET}" >&2
        return 1
    fi

    echo "${GREEN}Fetching up to $LIMIT active forked repositories...${RESET}"

    # Fetch forks and sync them in parallel
    gh repo list \
        --fork \
        --no-archived \
        --limit "$LIMIT" \
        --json nameWithOwner \
        --jq '.[].nameWithOwner' |
        xargs -r -I {} gh repo sync {}

    echo "${BOLD}${YELLOW}Finished syncing forked repositories.${RESET}"
}
