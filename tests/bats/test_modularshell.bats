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

@test "install moves an existing ~/.bashrc into the backup folder" {
  echo '# mine' >"$HOME/.bashrc"
  install_ms
  [ "$status" -eq 0 ]
  bak=("$HOME"/.config/bash.backup.*)
  [ "${#bak[@]}" -eq 1 ]
  [ "$(cat "${bak[0]}/.bashrc.home")" = '# mine' ]
  # moved, not copied: the new .bashrc is ours and no ~/.bashrc.backup.* is left behind
  grep -q "modularshell\|Modular .bashrc" "$HOME/.bashrc"
  [ -z "$(ls -d "$HOME"/.bashrc.backup.* 2>/dev/null)" ]
}

@test "install moves the old ~/.config/bash into the same backup folder" {
  mkdir -p "$HOME/.config/bash/functions"
  echo old >"$HOME/.config/bash/mine.bash"
  echo '# home' >"$HOME/.bashrc"
  install_ms
  [ "$status" -eq 0 ]
  bak=("$HOME"/.config/bash.backup.*)
  [ "${#bak[@]}" -eq 1 ]
  [ "$(cat "${bak[0]}/mine.bash")" = old ]
  [ "$(cat "${bak[0]}/.bashrc.home")" = '# home' ]
  [ ! -e "$HOME/.config/bash/mine.bash" ]
}

@test "an old .bashrc copy inside ~/.config/bash is not overwritten by the home .bashrc" {
  mkdir -p "$HOME/.config/bash"
  echo '# in-config copy' >"$HOME/.config/bash/.bashrc"
  echo '# home' >"$HOME/.bashrc"
  install_ms
  bak=("$HOME"/.config/bash.backup.*)
  [ "$(cat "${bak[0]}/.bashrc")" = '# in-config copy' ]
  [ "$(cat "${bak[0]}/.bashrc.home")" = '# home' ]
}

@test "install does not touch ~/.bashrc.local when backing up" {
  echo 'export KEEP=1' >"$HOME/.bashrc.local"
  echo '# home' >"$HOME/.bashrc"
  install_ms
  [ "$(cat "$HOME/.bashrc.local")" = 'export KEEP=1' ]
}

@test "fresh home creates no backup folder" {
  install_ms
  [ "$status" -eq 0 ]
  [ -z "$(ls -d "$HOME"/.config/bash.backup.* 2>/dev/null)" ]
}

@test "bad checkout fails before anything is moved" {
  echo '# mine' >"$HOME/.bashrc"
  work="$BATS_TEST_TMPDIR/empty" && mkdir -p "$work"
  cp "$REPO_DIR/modularshell/install.sh" "$work/"
  cd "$work" && run setsid -w ./install.sh --yes </dev/null
  [ "$status" -eq 1 ]
  [ "$(cat "$HOME/.bashrc")" = '# mine' ]
  [ -z "$(ls -d "$HOME"/.config/bash.backup.* 2>/dev/null)" ]
}

@test "main-installer step moves ~/.bashrc and ~/.config/bash into one backup folder" {
  mkdir -p "$HOME/.config/bash"
  echo old >"$HOME/.config/bash/mine.bash"
  echo '# home' >"$HOME/.bashrc"
  run bash -c "
    _REPO_ROOT='$REPO_DIR'
    log() { :; }
    run_cmd() { bash -c \"\$*\"; }
    source '$REPO_DIR/functions/modularshell.sh'
    _ms_check_sources && _ms_backup_existing && _ms_install_files"
  [ "$status" -eq 0 ]
  bak=("$HOME"/.config/bash.backup.*)
  [ "${#bak[@]}" -eq 1 ]
  [ "$(cat "${bak[0]}/.bashrc.home")" = '# home' ]
  [ "$(cat "${bak[0]}/mine.bash")" = old ]
  [ -f "$HOME/.bashrc" ] && [ -f "$HOME/.config/bash/aliases.bash" ]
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

# ---------------------------------------------------------------------------
# Re-sourcing: PATH and PROMPT_COMMAND must not grow on every reload
# ---------------------------------------------------------------------------

# Run a snippet in an interactive shell that has loaded the installed .bashrc.
ishell() { run env HOME="$HOME" TERM=xterm-256color bash -i -c "$1" </dev/null; }
clean() { printf '%s\n' "$output" | grep -v 'terminal process group\|no job control'; }

@test "path_prepend adds a directory once, skips duplicates and missing directories" {
  install_ms
  mkdir -p "$HOME/aa" "$HOME/bb"
  ishell 'path_prepend "$HOME/aa"; path_prepend "$HOME/aa" "$HOME/bb" "$HOME/nope"; printf "%s\n" "${PATH%%:*}" "$(tr : "\n" <<<"$PATH" | grep -cx "$HOME/aa")" "$(tr : "\n" <<<"$PATH" | grep -cx "$HOME/nope")"'
  [ "$(clean | tail -3 | sed -n 1p)" = "$HOME/bb" ]
  [ "$(clean | tail -3 | sed -n 2p)" = "1" ]
  [ "$(clean | tail -3 | sed -n 3p)" = "0" ]
}

@test "path_append puts new directories last and is idempotent" {
  install_ms
  mkdir -p "$HOME/cc"
  ishell 'path_append "$HOME/cc"; path_append "$HOME/cc"; printf "%s\n" "${PATH##*:}" "$(tr : "\n" <<<"$PATH" | grep -cx "$HOME/cc")"'
  [ "$(clean | tail -2 | sed -n 1p)" = "$HOME/cc" ]
  [ "$(clean | tail -2 | sed -n 2p)" = "1" ]
}

@test "reloading ~/.bashrc does not duplicate PATH entries from the seeded .bashrc.local" {
  install_ms
  mkdir -p "$HOME/.cargo/bin"
  ishell 'source ~/.bashrc >/dev/null 2>&1; source ~/.bashrc >/dev/null 2>&1; tr : "\n" <<<"$PATH" | grep -cx "$HOME/.cargo/bin"'
  [ "$(clean | tail -1)" = "1" ]
}

@test "reloading ~/.bashrc keeps one history-sync hook in PROMPT_COMMAND" {
  install_ms
  ishell 'source ~/.bashrc >/dev/null 2>&1; source ~/.bashrc >/dev/null 2>&1; grep -o "history -a" <<<"$PROMPT_COMMAND" | wc -l'
  [ "$(clean | tail -1)" = "1" ]
}
