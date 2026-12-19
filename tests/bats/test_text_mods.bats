#!/usr/bin/env bats
# Tests for libs/text_mods.bash, the compatibility layer over the tput libs.
# Run from repo root: bats tests/bats/test_text_mods.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"
TM="$REPO_DIR/libs/text_mods.bash"

# Every name the pre-tput text_mods.bash defined.
NAMES="RESET NC BOLD DIM ITALIC UNDERLINE BLINK REVERSE HIDDEN STRIKETHROUGH
NO_BOLD NO_DIM NO_ITALIC NO_UNDERLINE NO_BLINK NO_REVERSE NO_HIDDEN NO_STRIKETHROUGH
BLACK RED GREEN YELLOW BLUE MAGENTA CYAN WHITE
BRIGHT_BLACK BRIGHT_RED BRIGHT_GREEN BRIGHT_YELLOW BRIGHT_BLUE BRIGHT_MAGENTA BRIGHT_CYAN BRIGHT_WHITE
BG_BLACK BG_RED BG_GREEN BG_YELLOW BG_BLUE BG_MAGENTA BG_CYAN BG_WHITE
BG_BRIGHT_BLACK BG_BRIGHT_RED BG_BRIGHT_GREEN BG_BRIGHT_YELLOW BG_BRIGHT_BLUE BG_BRIGHT_MAGENTA BG_BRIGHT_CYAN BG_BRIGHT_WHITE
FG_256 BG_256 FG_RGB BG_RGB"

@test "defines every name the old file did" {
  run env TERM=xterm-256color bash -c "
    source '$TM'
    for n in ${NAMES//$'\n'/ }; do [[ -v \$n ]] || echo \"missing \$n\"; done"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "colors are real escape bytes on a color terminal" {
  run env TERM=xterm-256color bash -c "source '$TM'; printf '%s' \"\$RED\" | od -c | head -1"
  [[ "$output" == *"033"* ]]
  [[ "$output" != *"\\\\"* ]]
}

@test "NC and RESET are the same value" {
  run env TERM=xterm-256color bash -c "source '$TM'; [[ -n \$NC && \$NC == \$RESET ]]"
  [ "$status" -eq 0 ]
}

@test "NO_COLOR empties every color and modifier" {
  run env TERM=xterm-256color NO_COLOR=1 bash -c "
    source '$TM'
    for n in RESET NC BOLD RED BRIGHT_CYAN BG_YELLOW NO_BOLD; do [[ -z \${!n} ]] || echo \"set \$n\"; done"
  [ "$status" -eq 0 ]
  [ -z "$output" ]
}

@test "sourcing survives set -euo pipefail with TERM unset" {
  run env -u TERM bash -c "set -euo pipefail; source '$TM'; echo ok"
  [ "$status" -eq 0 ]
  [ "$output" = "ok" ]
}

@test "sourcing survives set -euo pipefail with TERM=dumb" {
  run env TERM=dumb bash -c "set -euo pipefail; source '$TM'; echo ok"
  [ "$status" -eq 0 ]
  [ "$output" = "ok" ]
}

@test "sourcing survives set -euo pipefail when tput is not installed" {
  run env TERM=xterm PATH= "$(command -v bash)" -c "set -euo pipefail; source '$TM'; echo ok"
  [ "$status" -eq 0 ]
  [ "$output" = "ok" ]
}

@test "leaves no helper variables or tput shadow behind" {
  run env TERM=xterm-256color bash -c "source '$TM'; declare -F tput; compgen -v _tm_"
  [ -z "$output" ]
}

@test "loads the full 256-color palette and the modifiers" {
  run env TERM=xterm-256color bash -c "source '$TM'; [[ -v GREY50 && -v BG_GREY50 && -v DARK_ORANGE && -v ITALIC_OFF ]] && echo ok"
  [ "$output" = "ok" ]
}

@test "fast tput path gives byte-identical values to the real tput for every color" {
  # Reference: color_setaf.bash sourced with the real tput; actual: via the shim.
  names="$(grep -oE '^[A-Z_0-9]+=' "$REPO_DIR/libs/color_setaf.bash" | tr -d '=')"
  ref="$(env TERM=xterm-256color bash -c "source '$REPO_DIR/libs/color_setaf.bash'; for n in $(echo $names); do printf '%s=%q\n' \$n \"\${!n}\"; done")"
  got="$(env TERM=xterm-256color bash -c "source '$TM'; for n in $(echo $names); do printf '%s=%q\n' \$n \"\${!n}\"; done")"
  [ -n "$ref" ]
  [ "$ref" = "$got" ]
}

@test "falls back to the real tput when the terminal is not xterm-like" {
  # linux console uses different sequences; values must still match real tput.
  run env TERM=linux bash -c "source '$TM'; [[ \"\$RED\" == \"\$(tput setaf 1)\" ]] && echo ok"
  [ "$output" = "ok" ]
}

@test "works when sourced by bare file name from the libs directory" {
  run env TERM=xterm-256color bash -c "cd '$REPO_DIR/libs' && source text_mods.bash && [[ -n \$BOLD && -n \$RED ]] && echo ok"
  [ "$output" = "ok" ]
}
