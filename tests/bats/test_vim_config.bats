#!/usr/bin/env bats
# Tests for vim-config/install.sh and vim-config/depends.sh
# Run from repo root: bats tests/bats/test_vim_config.bats
#
# Every test runs against a throwaway $HOME and a PATH that holds only stubs
# plus the few coreutils the scripts need, so nothing touches the real config,
# the network or the package manager.

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"
INSTALL="$REPO_DIR/vim-config/install.sh"
DEPENDS="$REPO_DIR/vim-config/depends.sh"

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  unset XDG_CONFIG_HOME
  export NO_COLOR=1

  STUBS="$BATS_TEST_TMPDIR/bin"
  CALLS="$BATS_TEST_TMPDIR/calls.log"
  mkdir -p "$STUBS"
  : >"$CALLS"
  # Real tools the scripts call; everything else must come from a stub.
  local t
  for t in date mv mkdir cp grep dirname cat ln rm id chmod ls readlink env bash; do
    ln -s "$(command -v "$t")" "$STUBS/$t"
  done
  # vim stub: record the call and mimic the loader cloning vim-hexokinase.
  cat >"$STUBS/vim" <<'EOF'
#!/bin/sh
echo "vim $*" >>"$CALLS"
d="${XDG_CONFIG_HOME:-$HOME/.config}/vim/plugged/vim-hexokinase"
mkdir -p "$d" && : >"$d/Makefile"
EOF
  chmod +x "$STUBS/vim"
  export CALLS
  BASH_BIN="$(command -v bash)"
  export PATH="$STUBS"
}

# stub NAME: a command that just records its arguments.
stub() {
  printf '#!/bin/sh\necho "%s $*" >>"$CALLS"\n' "$1" >"$STUBS/$1"
  chmod +x "$STUBS/$1"
}

# --no-deps: these tests cover config placement; dependency handling has its own.
run_install() { run "$BASH_BIN" "$INSTALL" --no-deps; }

# ---------------------------------------------------------------------------
# install.sh: config placement
# ---------------------------------------------------------------------------

@test "install: fresh home gets the config, a ~/.vimrc shim and a bootstrap run" {
  run_install
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/vim/vimrc" ]
  [ -f "$HOME/.config/vim/coc-settings.json" ]
  [ "$(cat "$HOME/.vimrc")" = "source $HOME/.config/vim/vimrc" ]
  # -N matters: without it Vim stays compatible and breaks \ continuations.
  grep -qF "vim -es -N -u $HOME/.config/vim/vimrc" "$CALLS"
}

@test "install: never ships or creates a plugged/ directory from the repo copy" {
  [ ! -e "$REPO_DIR/vim-config/vim/plugged" ]
}

@test "install: honors XDG_CONFIG_HOME" {
  export XDG_CONFIG_HOME="$BATS_TEST_TMPDIR/xdg"
  run_install
  [ "$status" -eq 0 ]
  [ -f "$XDG_CONFIG_HOME/vim/vimrc" ]
  [ ! -e "$HOME/.config/vim" ]
  [ "$(cat "$HOME/.vimrc")" = "source $XDG_CONFIG_HOME/vim/vimrc" ]
}

@test "install: existing plain config dir is moved to .bak.<timestamp>" {
  mkdir -p "$HOME/.config/vim"
  echo old >"$HOME/.config/vim/mine.vim"
  run_install
  [ "$status" -eq 0 ]
  [ -f "$HOME/.config/vim/vimrc" ]
  [ ! -e "$HOME/.config/vim/mine.vim" ]
  bak=("$HOME"/.config/vim.bak.*)
  [ -f "${bak[0]}/mine.vim" ]
}

@test "install: existing git checkout is left untouched" {
  mkdir -p "$HOME/.config/vim/.git"
  echo mine >"$HOME/.config/vim/vimrc"
  run_install
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.config/vim/vimrc")" = "mine" ]
  [[ "$output" == *"git repo"* ]]
  [ -z "$(ls -d "$HOME"/.config/vim.bak.* 2>/dev/null)" ]
}

@test "install: rerun is idempotent for the shim" {
  run_install
  run_install
  [ "$status" -eq 0 ]
  [ "$(grep -c . "$HOME/.vimrc")" -eq 1 ]
}

# ---------------------------------------------------------------------------
# install.sh: ~/.vimrc handling
# ---------------------------------------------------------------------------

@test "install: foreign ~/.vimrc is kept and a warning explains the fix" {
  echo 'set nocompatible' >"$HOME/.vimrc"
  run_install
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.vimrc")" = "set nocompatible" ]
  [[ "$output" == *"source $HOME/.config/vim/vimrc"* ]]
}

@test "install: ~/.vimrc that already sources the config is not warned about" {
  mkdir -p "$HOME/.config/vim"
  echo "source $HOME/.config/vim/vimrc" >"$HOME/.vimrc"
  run_install
  [ "$status" -eq 0 ]
  [[ "$output" != *"takes precedence"* ]]
}

# ---------------------------------------------------------------------------
# install.sh: plugin bootstrap
# ---------------------------------------------------------------------------

@test "install: a failing plugin bootstrap warns but does not abort" {
  printf '#!/bin/sh\nexit 1\n' >"$STUBS/vim"
  run_install
  [ "$status" -eq 0 ]
  [[ "$output" == *"PlugUpdate"* ]]
  [[ "$output" == *"Vim setup complete"* ]]
}

@test "install: builds vim-hexokinase when go and make are present" {
  stub go
  stub make
  run_install
  [ "$status" -eq 0 ]
  grep -q "^make -C $HOME/.config/vim/plugged/vim-hexokinase hexokinase" "$CALLS"
}

@test "install: missing go skips hexokinase with a warning, exit 0" {
  stub make
  run_install
  [ "$status" -eq 0 ]
  [[ "$output" == *"skipping vim-hexokinase"* ]]
  ! grep -q '^make' "$CALLS"
}

@test "install: warns when coc.nvim is not built" {
  run_install
  [[ "$output" == *"coc.nvim not built"* ]]
}

@test "install: no coc warning once build/index.js exists" {
  printf '#!/bin/sh\nd="$HOME/.config/vim/plugged/coc.nvim/build"\nmkdir -p "$d" && : >"$d/index.js"\n' >"$STUBS/vim"
  run_install
  [ "$status" -eq 0 ]
  [[ "$output" != *"coc.nvim not built"* ]]
}

# ---------------------------------------------------------------------------
# install.sh: standalone dependency handling
# ---------------------------------------------------------------------------

@test "install: runs depends.sh first by default (no-op when all tools exist)" {
  local c
  for c in git rg fzf fd node npm go make; do stub "$c"; done
  run "$BASH_BIN" "$INSTALL"
  [ "$status" -eq 0 ]
  [[ "$output" == *"already present"* ]]
  [ -f "$HOME/.config/vim/vimrc" ]
}

@test "install: aborts before touching the config when dependencies cannot be installed" {
  stub git
  run "$BASH_BIN" "$INSTALL"
  [ "$status" -eq 1 ]
  [[ "$output" == *"dependency install failed"* ]]
  [ ! -e "$HOME/.config/vim" ]
}

# ---------------------------------------------------------------------------
# depends.sh
# ---------------------------------------------------------------------------

@test "depends: everything present means no package manager and no sudo" {
  local c
  for c in git rg fzf fd node npm go make; do stub "$c"; done
  stub sudo
  stub apt-get
  run "$BASH_BIN" "$DEPENDS"
  [ "$status" -eq 0 ]
  [[ "$output" == *"already present"* ]]
  ! grep -qE '^(sudo|apt-get)' "$CALLS"
}

@test "depends: Debian fdfind gets linked to ~/.local/bin/fd" {
  local c
  for c in git rg fzf fdfind node npm go make; do stub "$c"; done
  run "$BASH_BIN" "$DEPENDS"
  [ "$status" -eq 0 ]
  [ -L "$HOME/.local/bin/fd" ]
  [ "$(readlink "$HOME/.local/bin/fd")" = "$STUBS/fdfind" ]
}

@test "depends: missing tools with no package manager fails with a clear error" {
  stub git
  run "$BASH_BIN" "$DEPENDS"
  [ "$status" -ne 0 ]
  [[ "$output" == *"Could not detect package manager"* ]]
}

@test "depends: pacman path installs one transaction with --needed and no -Syu" {
  stub pacman
  stub sudo
  # sudo stub must exec its arguments so the pacman stub records them.
  printf '#!/bin/sh\nexec "$@"\n' >"$STUBS/sudo"
  chmod +x "$STUBS/sudo"
  run "$BASH_BIN" "$DEPENDS"
  # Tools never appear after the fake install, so the final check fails; the
  # recorded pacman call is what is under test.
  grep -q '^pacman -S --needed --noconfirm git vim ripgrep fzf fd nodejs npm go make gcc curl' "$CALLS"
  ! grep -q -- '-Syu' "$CALLS"
}
