#!/usr/bin/env bats
# Tests for modularshell/install.sh, functions/modularshell.sh and the installed
# shell startup. Everything runs against a throwaway $HOME.
# Run from repo root: bats tests/bats/test_modularshell.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  export NO_COLOR=1
  # Never run a real package manager from the tests, whatever the host has.
  export MODULARSHELL_INSTALL_CMD=true
}

# setsid drops the controlling terminal, the situation (CI, ssh -T) that used to
# crash the optional-tools prompt: /dev/tty exists but cannot be opened.
# It also cds to its own directory, so it works from anywhere.
install_ms() { run setsid -w "$REPO_DIR/modularshell/install.sh" --yes </dev/null; }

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
  run setsid -w "$work/install.sh" --yes </dev/null
  [ "$status" -eq 1 ]
  [ "$(cat "$HOME/.bashrc")" = '# mine' ]
  [ -z "$(ls -d "$HOME"/.config/bash.backup.* 2>/dev/null)" ]
}

@test "install never ships real secrets" {
  run grep -rIE 'nvapi-|sk-ant-|hf_[A-Za-z]{20}|sk-unsloth' "$REPO_DIR/modularshell"
  [ "$status" -eq 1 ]
}

# ---------------------------------------------------------------------------
# functions/modularshell.sh: thin wrapper over the same installer
# ---------------------------------------------------------------------------

# Source the wrapper with the main installer's globals stubbed; RUN_LOG records
# every command it would run.
wrapper() {
  run bash -c "
    _REPO_ROOT='$REPO_DIR' ASSUME_YES=$1 DRY_RUN=${2:-0} PM_INSTALL_CMD='sudo apt install -y'
    log() { :; }
    run_cmd() { echo \"\$*\" >>'$BATS_TEST_TMPDIR/run.log'; [ \$DRY_RUN -eq 1 ] || setsid -w bash -c \"\$*\" </dev/null; }
    source '$REPO_DIR/functions/modularshell.sh'
    do_modularshell </dev/null"
}

@test "wrapper with --yes runs the one installer non-interactively and installs everything" {
  wrapper 1
  [ "$status" -eq 0 ]
  grep -q "install.sh' --yes" "$BATS_TEST_TMPDIR/run.log"
  grep -q "MODULARSHELL_INSTALL_CMD='sudo apt install -y'" "$BATS_TEST_TMPDIR/run.log"
  [ -f "$HOME/.bashrc" ] && [ -f "$HOME/.bashrc.local" ] && [ -f "$HOME/.config/bash/functions/user.bash" ]
}

@test "wrapper dry-run changes nothing" {
  wrapper 1 1
  [ "$status" -eq 0 ]
  [ -z "$(ls -A "$HOME")" ]
}

@test "wrapper installs the same files as running the installer directly" {
  wrapper 1
  a="$(cd "$HOME" && find . -type f | sort)"
  # A second throwaway home, rather than deleting and reusing the first.
  export HOME="$BATS_TEST_TMPDIR/home2"
  mkdir -p "$HOME"
  install_ms
  b="$(cd "$HOME" && find . -type f | sort)"
  [ -n "$a" ] && [ "$a" = "$b" ]
}

@test "installer --dry-run prints the plan and changes nothing" {
  echo '# mine' >"$HOME/.bashrc"
  run "$REPO_DIR/modularshell/install.sh" --yes --dry-run
  [ "$status" -eq 0 ]
  [[ "$output" == *"dry-run"* ]]
  [[ "$output" == *"Dry run complete"* ]]
  [ "$(cat "$HOME/.bashrc")" = '# mine' ]
  [ ! -e "$HOME/.config/bash" ]
}

@test "installer rejects unknown options" {
  run "$REPO_DIR/modularshell/install.sh" --nope
  [ "$status" -eq 2 ]
}

@test "installer without --yes and without a terminal cancels instead of installing" {
  run setsid -w "$REPO_DIR/modularshell/install.sh" </dev/null
  [ "$status" -eq 1 ]
  [[ "$output" == *"cancelled"* ]]
  [ ! -e "$HOME/.bashrc" ]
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

# ---------------------------------------------------------------------------
# A broken module must be reported, not hidden
# ---------------------------------------------------------------------------

@test "a module with a syntax error is reported with its path and the shell's own message" {
  install_ms
  printf 'this is ( not valid bash\n' >"$HOME/.config/bash/zz_broken.bash"
  ishell 'echo shell-still-works'
  [[ "$output" == *"zz_broken.bash"* ]]
  [[ "$output" == *"syntax error"* ]]
  [[ "$output" == *"Warning: Error loading $HOME/.config/bash/zz_broken.bash"* ]]
  [[ "$output" == *"shell-still-works"* ]]
}

@test "a broken function file is reported and the other functions still load" {
  install_ms
  printf 'oops (\n' >"$HOME/.config/bash/functions/zz_broken.bash"
  ishell 'type -t mkcd'
  [[ "$output" == *"Warning: Error loading $HOME/.config/bash/functions/zz_broken.bash"* ]]
  [[ "$output" == *"function"* ]]
}

@test "a healthy install prints no load warnings" {
  install_ms
  ishell 'echo ok'
  [[ "$output" != *"Error loading"* ]]
}

@test "declare -A in a module stays global (loaders are not wrapped in a function)" {
  install_ms
  printf 'declare -A ms_probe=([k]=v)\n' >"$HOME/.config/bash/zz_probe.bash"
  ishell 'echo "probe=${ms_probe[k]:-MISSING}"'
  [[ "$output" == *"probe=v"* ]]
}

# --- bat / bat-extras -------------------------------------------------------

# bat_support <stub definitions>: source the installer (it only defines functions
# when sourced) and run install_bat_support in dry-run with the given stubs.
bat_support() {
  run bash -c "source '$REPO_DIR/modularshell/install.sh'
    DRY_RUN=1
    $1
    install_bat_support"
}

@test "bat-extras is installed when bat is, without asking (ask_yn would say no)" {
  bat_support 'command_exists() { case $1 in bat) return 0 ;; *) return 1 ;; esac; }; ask_yn() { return 1; }'
  [ "$status" -eq 0 ]
  [[ "$output" == *"[dry-run] true bat-extras"* ]]
  [[ "$output" == *"bat config deployed"* ]]
}

@test "bat missing and accepted: bat and bat-extras are separate installs" {
  bat_support 'command_exists() { return 1; }; ask_yn() { return 0; }'
  # a plain "bat" install (not just the prefix of "bat-extras")
  printf '%s\n' "$output" | grep -Eq '\[dry-run\] true bat([^-]|$)'
  [[ "$output" == *"[dry-run] true bat-extras"* ]]
  [[ "$output" != *"true bat bat-extras"* ]]
}

@test "bat missing and declined: nothing is installed" {
  bat_support 'command_exists() { return 1; }; ask_yn() { return 1; }'
  [[ "$output" != *"[dry-run]"* ]]
}

@test "nothing is installed when batman is already there" {
  bat_support 'command_exists() { case $1 in bat|batman) return 0 ;; *) return 1 ;; esac; }; ask_yn() { return 0; }'
  [[ "$output" != *"[dry-run] true"* ]]
  [[ "$output" == *"bat config deployed"* ]]
}

@test "a distro without bat-extras warns and still deploys bat.bash" {
  bat_support 'command_exists() { case $1 in bat) return 0 ;; *) return 1 ;; esac; }; run() { return 1; }'
  [[ "$output" == *"bat-extras is not available here"* ]]
}

@test "the main installer's package list includes bat-extras next to bat" {
  awk '/^# Shell Tools/{f=1;next} /^#/{f=0} f' "$REPO_DIR/packages/pkg-list.txt" >"$BATS_TEST_TMPDIR/shell-tools"
  grep -qx 'bat' "$BATS_TEST_TMPDIR/shell-tools"
  grep -qx 'bat-extras' "$BATS_TEST_TMPDIR/shell-tools"
}

@test "bat theme defaults to 1337 and a user setting wins" {
  run env -u BAT_THEME bash -c "source '$REPO_DIR/modularshell/bash/bat.bash' 2>/dev/null; echo \"\$BAT_THEME\""
  [ "${lines[-1]}" = "1337" ]
  run env BAT_THEME=Dracula bash -c "source '$REPO_DIR/modularshell/bash/bat.bash' 2>/dev/null; echo \"\$BAT_THEME\""
  [ "${lines[-1]}" = "Dracula" ]
}

@test "1337 is a theme bat actually has" {
  command -v bat >/dev/null || skip "bat not installed"
  bat --list-themes | grep -qx '1337'
}
