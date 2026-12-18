#!/usr/bin/env bash
# Dependency installation for the Vim configuration.
# Plugins need: git (clone), node+npm (coc.nvim, coc-cspell-lite, copilot.vim),
# go+make (vim-hexokinase), plus ripgrep/fzf/fd for fzf.vim.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$script_dir/../libs/text_mods.bash"

log()  { printf "${BLUE}[*]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[+]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[!]${NC} %s\n" "$*"; }
err()  { printf "${RED}[x]${NC} %s\n" "$*" >&2; }

need_cmd() { command -v "$1" >/dev/null 2>&1; }

as_root() {
  if [[ "${EUID:-$(id -u)}" -eq 0 ]]; then
    "$@"
  elif need_cmd sudo; then
    sudo "$@"
  else
    err "Root privileges required but sudo not available."
    exit 1
  fi
}

detect_pm() {
  local pm
  for pm in apt-get:apt dnf:dnf yum:yum pacman:pacman zypper:zypper apk:apk brew:brew; do
    need_cmd "${pm%%:*}" && { echo "${pm##*:}"; return; }
  done
  echo unknown
}

# One transaction per PM. No -Syu on pacman (partial upgrades are the risk
# there, a full system upgrade is not this script's job); --needed skips
# anything already installed.
install_packages() {
  case "$1" in
    apt)
      as_root apt-get update -y
      as_root apt-get install -y git vim ripgrep fzf fd-find nodejs npm golang-go make gcc curl
      ;;
    dnf | yum)
      as_root "$1" install -y git vim-enhanced ripgrep fzf fd-find nodejs npm golang make gcc curl
      ;;
    pacman)
      as_root pacman -S --needed --noconfirm git vim ripgrep fzf fd nodejs npm go make gcc curl
      ;;
    zypper)
      as_root zypper --non-interactive install git vim ripgrep fzf fd nodejs npm go make gcc curl
      ;;
    apk)
      as_root apk add git vim ripgrep fzf fd nodejs npm go make gcc curl
      ;;
    brew)
      brew install git vim ripgrep fzf fd node go make curl
      ;;
    *)
      err "Unsupported package manager: $1"
      exit 1
      ;;
  esac
}

# Debian/Ubuntu ship fd as "fdfind"; fzf.vim and FZF_DEFAULT_COMMAND expect "fd".
link_fd() {
  need_cmd fd && return 0
  need_cmd fdfind || return 0
  mkdir -p "$HOME/.local/bin"
  ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
  export PATH="$HOME/.local/bin:$PATH"
  ok "Linked ~/.local/bin/fd -> fdfind (make sure ~/.local/bin is on PATH)"
}

main() {
  # Skip the whole install (and the sudo prompt) if nothing is missing.
  # Anything already on PATH (e.g. nvm's node) counts as present.
  local missing=() c
  for c in git vim rg fzf node npm go make; do need_cmd "$c" || missing+=("$c"); done
  need_cmd fd || need_cmd fdfind || missing+=(fd)
  if ((${#missing[@]} == 0)); then
    ok "All Vim dependencies already present"
    link_fd
    return 0
  fi

  local pm
  pm="$(detect_pm)"
  [[ "$pm" == unknown ]] && { err "Could not detect package manager"; exit 1; }
  log "Missing: ${missing[*]} (installing via $pm)"
  install_packages "$pm"
  link_fd

  # Hard requirements fail the run; go/make only cost hexokinase, so warn.
  for c in git vim rg fzf fd node npm; do
    need_cmd "$c" || { err "$c not found after install"; exit 1; }
  done
  for c in go make; do
    need_cmd "$c" || warn "$c missing: vim-hexokinase will not be built"
  done
  ok "Vim dependencies installed"
}

main "$@"
