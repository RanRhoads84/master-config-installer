#!/usr/bin/env bats
# Tests for modularshell/install.sh, functions/modularshell.sh and the installed
# shell startup. Everything runs against a throwaway $HOME.
# Run from repo root: bats tests/bats/test_modularshell.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  export NO_COLOR=1
}

# The installer reads its source files relatively, so it must run from modularshell/.
# setsid drops the controlling terminal, the situation (CI, ssh -T) that used to
# crash the optional-tools prompt: /dev/tty exists but cannot be opened.
install_ms() { cd "$REPO_DIR/modularshell" && run setsid -w ./install.sh --yes </dev/null; }

@test "install --yes with no terminal completes instead of dying at the prompts" {
  install_ms
  [ "$status" -eq 0 ]
  [[ "$output" == *"installed successfully"* ]]
}

@test "install puts config, libs, user functions and .bashrc in place" {
  install_ms
  [ "$status" -eq 0 ]
  for f in .bashrc .config/bash/aliases.bash .config/bash/prompt.bash \
    .config/bash/functions/user.bash .config/bash/functions/system.bash \
    .config/bash/libs/text_mods.bash .config/bash/libs/color_setaf.bash; do
    [ -f "$HOME/$f" ] || { echo "missing $f"; false; }
  done
}

@test "install seeds ~/.bashrc.local from the template" {
  install_ms
  [ -f "$HOME/.bashrc.local" ]
  cmp "$HOME/.bashrc.local" "$REPO_DIR/modularshell/bashrc.local.example"
}

@test "install never overwrites an existing ~/.bashrc.local" {
  echo 'export MY_KEY=secret' >"$HOME/.bashrc.local"
  install_ms
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.bashrc.local")" = 'export MY_KEY=secret' ]
}

@test "install backs up an existing ~/.bashrc" {
  echo '# mine' >"$HOME/.bashrc"
  install_ms
  [ "$status" -eq 0 ]
  bak=("$HOME"/.bashrc.backup.*)
  [ "$(cat "${bak[0]}")" = '# mine' ]
}

@test "install never ships real secrets" {
  run grep -rIE 'nvapi-|sk-ant-|hf_[A-Za-z]{20}|sk-unsloth' "$REPO_DIR/modularshell"
  [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# functions/modularshell.sh (the main installer's copy of the same step)
# ---------------------------------------------------------------------------

@test "main-installer step installs .bashrc and seeds .bashrc.local (was a failing 3-arg cp)" {
  run bash -c "
    _REPO_ROOT='$REPO_DIR'
    log() { :; }
    run_cmd() { bash -c \"\$*\"; }
    source '$REPO_DIR/functions/modularshell.sh'
    _ms_install_files"
  [ "$status" -eq 0 ]
  [ -f "$HOME/.bashrc" ]
  [ -f "$HOME/.bashrc.local" ]
  [ -f "$HOME/.config/bash/functions/user.bash" ]
}

@test "main-installer step does not overwrite an existing ~/.bashrc.local" {
  echo 'export KEEP=1' >"$HOME/.bashrc.local"
  run bash -c "
    _REPO_ROOT='$REPO_DIR'
    log() { :; }
    run_cmd() { bash -c \"\$*\"; }
    source '$REPO_DIR/functions/modularshell.sh'
    _ms_install_files"
  [ "$status" -eq 0 ]
  [ "$(cat "$HOME/.bashrc.local")" = 'export KEEP=1' ]
}

# ---------------------------------------------------------------------------
# Startup of the installed config
# ---------------------------------------------------------------------------

@test "installed config starts an interactive shell cleanly" {
  install_ms
  [ "$status" -eq 0 ]
  run env HOME="$HOME" TERM=xterm-256color bash -i -c 'type -t mkcd wake sysinfo als shelp pwd-gen' </dev/null
  # No tty here, so bash itself complains about job control; nothing else may.
  filtered="$(printf '%s\n' "$output" | grep -v 'terminal process group\|no job control')"
  [[ "$filtered" != *"stty"* ]]
  [[ "$filtered" != *"Warning: Error loading"* ]]
  [[ "$filtered" != *"command not found"* ]]
  [ "$(printf '%s\n' "$filtered" | grep -c '^function$')" -eq 6 ]
}

@test "installed prompt wraps every color in \\[ \\] so readline counts widths" {
  install_ms
  run env HOME="$HOME" TERM=xterm-256color bash -i -c 'printf "%s" "$PS1"' </dev/null
  # Every ESC that appears in PS1 must sit inside a \[ ... \] pair.
  ps1="$(printf '%s\n' "$output" | grep -v 'terminal process group\|no job control' | tail -1)"
  stripped="$(printf '%s' "$ps1" | sed -E 's/\\\[[^]]*\\\]//g')"
  [[ "$stripped" != *$'\e'* ]]
  [[ "$stripped" != *'\e['* ]]
}
