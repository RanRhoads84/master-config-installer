#!/usr/bin/env bats
# The install summary box: every row must have the same visible width, with the
# real tput-based colors on (the reset sequence there is ESC ( B ESC [ m, which
# once broke the padding). Run from repo root: bats tests/bats/test_summary.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

# render: print a summary with a mix of statuses, colors on.
render() {
  env -u NO_COLOR TERM=xterm-256color LC_ALL=C.UTF-8 bash -c "
    source '$REPO_DIR/libs/text_mods.bash'
    source '$REPO_DIR/functions/summary.sh'
    _summary_record 'Vim config' installed
    _summary_record 'Theming assets' installed 'fonts + wallpapers'
    _summary_record 'Flatpak' installed 'Flathub remote configured'
    _summary_record 'VS Code' failed 'yay not installed'
    _summary_record 'ModularShell' installed
    _summary_record 'Git config' skipped 'not now'
    _summary_record 'AUR Helper' already_installed 'yay'
    _PKG_INSTALLED=47 _PKG_ALREADY_INSTALLED=19 _PKG_FAILED=1
    _PKG_FAILED_NAMES=(zz-bad)
    print_install_summary </dev/null"
}

# widths: visible width of each box line (escape sequences removed).
widths() {
  python3 -c '
import re, sys
esc = re.compile(r"\x1b(\[[0-9;?]*[A-Za-z]|\([A-Z0-9]|\)[A-Z0-9])")
lines = [esc.sub("", l.rstrip("\n")) for l in sys.stdin]
w = {len(l) for l in lines if l and l[0] in "╔║╠╚"}
print(" ".join(map(str, sorted(w))))'
}

@test "summary box: every row has the same visible width with tput colors" {
  command -v python3 >/dev/null || skip "python3 not installed"
  run render
  [ "$status" -eq 0 ]
  w="$(printf '%s\n' "$output" | widths)"
  echo "widths seen: $w"
  # one width only
  [[ "$w" =~ ^[0-9]+$ ]]
}

@test "summary box: also aligned with colors off" {
  command -v python3 >/dev/null || skip "python3 not installed"
  run env NO_COLOR=1 TERM=dumb LC_ALL=C.UTF-8 bash -c "
    source '$REPO_DIR/libs/text_mods.bash'
    source '$REPO_DIR/functions/summary.sh'
    _summary_record 'Vim config' installed
    _summary_record 'VS Code' failed 'yay not installed'
    print_install_summary </dev/null"
  w="$(printf '%s\n' "$output" | widths)"
  [[ "$w" =~ ^[0-9]+$ ]]
}

# The main menu table: every border and row must have one visible width. The
# placeholder cells in the Setup rows used to be a multibyte "─" inside a printf
# field width, which pads by bytes and pulled those rows' dividers left.
@test "main menu table: every line has the same visible width" {
  command -v python3 >/dev/null || skip "python3 not installed"
  printf '# T\nzz-1\n' >"$BATS_TEST_TMPDIR/pk.txt"
  cd "$REPO_DIR"
  run bash -c "echo 0 | PKG_LIST='$BATS_TEST_TMPDIR/pk.txt' IGNORE_PKG_DB=1 NO_COLOR=1 TERM=dumb LC_ALL=C.UTF-8 ./install.sh --dry-run --pm apt --log '$BATS_TEST_TMPDIR/l.log'"
  [ "$status" -eq 0 ]
  w="$(printf '%s\n' "$output" | python3 -c '
import re, sys
esc = re.compile(r"\x1b(\[[0-9;?]*[A-Za-z]|\([A-Z0-9])")
lines = [esc.sub("", l.rstrip("\n")) for l in sys.stdin]
print(" ".join(map(str, sorted({len(l) for l in lines if l.startswith(("  │", "  ├", "  ┌", "  └"))}))))')"
  echo "widths seen: $w"
  [[ "$w" =~ ^[0-9]+$ ]]
}
