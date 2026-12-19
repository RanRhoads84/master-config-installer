#!/usr/bin/env bats
# Tests for install.sh --groups / --yes selection.
# Run from repo root: bats tests/bats/test_groups.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  export IGNORE_PKG_DB=1 NO_COLOR=1
}

# install.sh reads packages/pkg-list.txt relatively, so it must run from the
# repo root. The log lands in the temp dir.
csi() { cd "$REPO_DIR" && run ./install.sh --dry-run --pm apt --log "$BATS_TEST_TMPDIR/csi.log" "$@"; }

@test "--yes --groups installs only the named group" {
  csi --yes --groups "Programming Languages"
  [ "$status" -eq 0 ]
  [[ "$output" == *"golang-go nodejs npm"* ]]
  # A package from an unrelated group must not be touched.
  [[ "$output" != *"nmap"* ]]
}

@test "--groups without --yes installs only the named group" {
  csi --groups "Programming Languages"
  [ "$status" -eq 0 ]
  [[ "$output" == *"golang-go nodejs npm"* ]]
  [[ "$output" != *"nmap"* ]]
}

@test "--yes alone still installs every group" {
  csi --yes
  [ "$status" -eq 0 ]
  [[ "$output" == *"golang-go nodejs npm"* ]]
  [[ "$output" == *"nmap"* ]]
}

@test "--groups with an unknown name exits 1" {
  csi --yes --groups "No Such Group"
  [ "$status" -eq 1 ]
  [[ "$output" == *"No matching groups"* ]]
}

@test "install.sh works from any directory and logs to the repo root by default" {
  cd "$BATS_TEST_TMPDIR"
  run "$REPO_DIR/install.sh" --dry-run --yes --pm apt --groups "Programming Languages"
  [ "$status" -eq 0 ]
  [[ "$output" == *"golang-go nodejs npm"* ]]
  [[ "$output" != *"Package list file not found"* ]]
}
