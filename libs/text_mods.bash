#!/usr/bin/env bash
# shellcheck disable=SC2034  # library: variables are consumed by the sourcing script
# text_mods.bash: compatibility layer for the installers.
#
# The installers source this file and expect the names the old hardcoded-ANSI
# version provided (RED, BRIGHT_CYAN, BG_YELLOW, BOLD, NC, NO_BOLD, ...). The
# values now come from tput (see mod_setaf.bash and color_setaf.bash), so they
# follow $TERM and are real escape bytes rather than '\033[..m' text.
#
# Safe under `set -euo pipefail`: with NO_COLOR set, $TERM unset or dumb, or
# tput missing, every variable is defined but empty, and sourcing never fails.
# All 256 colors (color_setaf.bash) and the text modifiers (mod_setaf.bash) are
# loaded, so every name from both files is available.

_tm_dir="${BASH_SOURCE[0]%/*}"
[[ "${BASH_SOURCE[0]}" == */* ]] || _tm_dir=.   # sourced by bare name from its own directory

# tput is shadowed while sourcing so a missing terminal gives empty strings, not
# a non-zero exit that `set -e` would turn into a crash.
#
# color_setaf.bash calls `tput setaf N` / `tput setab N` ~500 times, and forking
# the real tput for each costs ~0.35s. On a terminal whose setaf/setab output
# matches the standard xterm sequences (probed below), the shadow builds those
# sequences itself, which cuts the load to ~0.12s with byte-identical results.
# Any other terminal falls back to the real tput.
_tm_fast=0
if [[ -z "${NO_COLOR:-}" ]] &&
  [[ "$(command tput setaf 5 2>/dev/null)" == $'\e[35m' &&
    "$(command tput setaf 12 2>/dev/null)" == $'\e[94m' &&
    "$(command tput setaf 200 2>/dev/null)" == $'\e[38;5;200m' &&
    "$(command tput setab 5 2>/dev/null)" == $'\e[45m' &&
    "$(command tput setab 12 2>/dev/null)" == $'\e[104m' &&
    "$(command tput setab 200 2>/dev/null)" == $'\e[48;5;200m' ]]; then
  _tm_fast=1
fi

tput() {
  [[ -n "${NO_COLOR:-}" ]] && return 0
  if ((_tm_fast)) && [[ "${1:-}" == setaf || "${1:-}" == setab ]]; then
    local base=30 hi=90
    [[ "$1" == setab ]] && base=40 hi=100
    if (($2 < 8)); then
      printf '\e[%dm' "$((base + $2))"
    elif (($2 < 16)); then
      printf '\e[%dm' "$((hi + $2 - 8))"
    else
      printf '\e[%d8;5;%dm' "$((base / 10))" "$2"
    fi
    return 0
  fi
  command tput "$@" 2>/dev/null || return 0
}

# shellcheck source=libs/mod_setaf.bash
. "$_tm_dir/mod_setaf.bash"
# shellcheck source=libs/color_setaf.bash
. "$_tm_dir/color_setaf.bash"

unset -f tput

# Names from the old file that tput has no single-capability name for.
NC="$RESET"
HIDDEN="$INVISIBLE"
STRIKETHROUGH="$STRIKE"
if [[ -n "$RESET" ]]; then
  # SGR "off" codes, same as the old file. Skipped when colors are disabled.
  NO_BOLD=$'\e[22m' NO_DIM=$'\e[22m' NO_ITALIC=$'\e[23m' NO_UNDERLINE=$'\e[24m'
  NO_BLINK=$'\e[25m' NO_REVERSE=$'\e[27m' NO_HIDDEN=$'\e[28m' NO_STRIKETHROUGH=$'\e[29m'
else
  NO_BOLD='' NO_DIM='' NO_ITALIC='' NO_UNDERLINE=''
  NO_BLINK='' NO_REVERSE='' NO_HIDDEN='' NO_STRIKETHROUGH=''
fi

# printf templates for 256-color and truecolor, unchanged from the old file.
FG_256='\033[38;5;%sm'
BG_256='\033[48;5;%sm'
FG_RGB='\033[38;2;%s;%s;%sm'
BG_RGB='\033[48;2;%s;%s;%sm'

unset _tm_dir _tm_fast
