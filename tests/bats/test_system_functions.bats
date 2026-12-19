#!/usr/bin/env bats
# Tests for modularshell/bash/functions/system.bash
# Run from repo root: bats tests/bats/test_system_functions.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"
SYS="$REPO_DIR/modularshell/bash/functions/system.bash"

@test "print_distro_logo without fastfetch prints one clean message line" {
  empty="$BATS_TEST_TMPDIR/empty" && mkdir -p "$empty"
  run env PATH="$empty" "$(command -v bash)" --norc -c "
    source '$SYS'; BOLD='' RED='' RESET=''
    print_distro_logo"
  [ "$status" -eq 0 ]
  [ "$output" = "fastfetch is not installed. Please install 'fastfetch' to display the distro logo." ]
}

@test "upgrade and newrecs forward their arguments to the pkg_* function" {
  run bash --norc -c "
    source '$SYS'
    pkg_init || exit 77
    pkg_upgrade() { echo \"up:\$*\"; }
    pkg_newrecs() { echo \"nr:\$*\"; }
    upgrade --a --b; newrecs --c"
  [ "$status" -ne 77 ] || skip "no supported package manager on this host"
  [ "$status" -eq 0 ]
  [[ "$output" == *"up:--a --b"* ]]
  [[ "$output" == *"nr:--c"* ]]
}

@test "system.bash is shellcheck-clean" {
  command -v shellcheck >/dev/null || skip "shellcheck not installed"
  run shellcheck -x "$SYS"
  [ "$status" -eq 0 ]
}
