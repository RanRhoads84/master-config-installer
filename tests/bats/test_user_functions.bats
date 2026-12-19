#!/usr/bin/env bats
# Tests for wake() in modularshell/bash/functions/user.bash.
# Run from repo root: bats tests/bats/test_user_functions.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"
USER_SH="$REPO_DIR/modularshell/bash/functions/user.bash"

setup() {
  STUBS="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$STUBS"
  printf '#!/bin/sh\necho "wakeonlan $*"\n' >"$STUBS/wakeonlan"
  chmod +x "$STUBS/wakeonlan"
  export PATH="$STUBS:$PATH"
}

@test "shipped user.bash contains no real hosts or MAC addresses" {
  # Only the documented placeholder MACs may appear.
  run bash -c "grep -oE '([0-9a-f]{2}:){5}[0-9a-f]{2}' '$USER_SH' | grep -vxE 'aa:bb:cc:dd:ee:ff|11:22:33:44:55:66'"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}

@test "wake: no hosts configured points at ~/.bashrc.local" {
  run bash --norc -c "source '$USER_SH'; wake nas"
  [ "$status" -eq 1 ]
  [[ "$output" == *".bashrc.local"* ]]
}

@test "wake: no argument prints usage" {
  run bash --norc -c "source '$USER_SH'; wake"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Usage: wake <user>"* ]]
}

@test "wake: unknown name is rejected" {
  run bash --norc -c "source '$USER_SH'; declare -A users=([nas]='10.1.1.1 aa:bb:cc:dd:ee:ff'); wake nope"
  [ "$status" -eq 1 ]
  [[ "$output" == *"Unknown user: nope"* ]]
}

@test "wake: known name sends the packet to its ip and mac" {
  run bash --norc -c "source '$USER_SH'; declare -A users=([nas]='10.1.1.1 aa:bb:cc:dd:ee:ff'); wake nas"
  [ "$status" -eq 0 ]
  [[ "$output" == *"wakeonlan -i 10.1.1.1 aa:bb:cc:dd:ee:ff"* ]]
}
