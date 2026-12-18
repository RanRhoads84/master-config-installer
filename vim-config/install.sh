#!/usr/bin/env bash
# Installs the Vim config into ~/.config/vim (XDG layout) and bootstraps plugins.
# Source of truth is the copy in ./vim; plugin updates are left to the config's
# own weekly loader in plugins.vim.
# Usage: install.sh [--no-deps]
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
. "$script_dir/../libs/text_mods.bash"

log()  { printf "${BLUE}[*]${NC} %s\n" "$*"; }
ok()   { printf "${GREEN}[+]${NC} %s\n" "$*"; }
warn() { printf "${YELLOW}[!]${NC} %s\n" "$*"; }

src="$script_dir/vim"
dest="${XDG_CONFIG_HOME:-$HOME/.config}/vim"

[[ -f "$src/vimrc" ]] || { printf '%s\n' "missing $src/vimrc" >&2; exit 1; }

# --- dependencies ---
# Standalone use: install whatever is missing first. depends.sh is a no-op (no
# sudo, no package manager) when everything is already on PATH. --no-deps skips
# it for callers that manage packages themselves.
if [[ "${1:-}" != "--no-deps" ]]; then
  "$script_dir/depends.sh" || { printf '%s\n' "dependency install failed; re-run with --no-deps to skip" >&2; exit 1; }
fi

# --- config files ---
if [[ -d "$dest/.git" ]]; then
  # A git checkout is the user's own working copy; never overwrite it.
  warn "$dest is a git repo, leaving config files untouched"
else
  if [[ -e "$dest" ]]; then
    bak="$dest.bak.$(date +%Y%m%d%H%M%S)"
    mv "$dest" "$bak"
    warn "Existing config moved to $bak"
  fi
  mkdir -p "$dest"
  cp -a "$src/." "$dest/"
  ok "Config installed to $dest"
fi

# --- ~/.vimrc shim ---
# The config's vimrc sources absolute ~/.config/vim paths. Vim < 9.1 does not
# look in ~/.config/vim, so a one-line shim makes every version find it.
if [[ ! -e "$HOME/.vimrc" ]]; then
  printf 'source %s/vimrc\n' "$dest" >"$HOME/.vimrc"
  ok "Wrote ~/.vimrc shim"
elif ! grep -qF "$dest/vimrc" "$HOME/.vimrc"; then
  warn "$HOME/.vimrc exists and takes precedence over $dest/vimrc; add: source $dest/vimrc"
fi

# --- plugin bootstrap ---
# Sourcing the vimrc clones missing plugins (and runs npm builds for those with
# a package.json). -es keeps it non-interactive; -N is needed because -u <file>
# leaves Vim in compatible mode, which breaks the config's \ line continuations.
# Failures here must not abort.
log "Bootstrapping plugins (needs network)"
vim -es -N -u "$dest/vimrc" -c 'qa!' </dev/null || warn "Plugin bootstrap exited non-zero; re-run :PlugUpdate inside vim"

# vim-hexokinase is a Go binary, built via make; the loader only handles npm.
hexo="$dest/plugged/vim-hexokinase"
if [[ -f "$hexo/Makefile" && ! -x "$hexo/hexokinase/hexokinase" ]]; then
  if command -v go >/dev/null && command -v make >/dev/null; then
    if make -C "$hexo" hexokinase; then ok "Built vim-hexokinase"; else warn "vim-hexokinase build failed"; fi
  else
    warn "go/make missing, skipping vim-hexokinase build"
  fi
fi

[[ -f "$dest/plugged/coc.nvim/build/index.js" ]] || warn "coc.nvim not built (needs node >= 16 and network); open vim once online"

ok "Vim setup complete"
