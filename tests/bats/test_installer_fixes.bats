#!/usr/bin/env bats
# Package-install behavior of install.sh: apt availability, name mapping,
# failure logging/retry/exit status, pacman sync, and the AUR helper option.
# Everything runs against stubbed package managers and a made-up package list.
# Run from repo root: bats tests/bats/test_installer_fixes.bats

REPO_DIR="$(cd "$(dirname "$BATS_TEST_FILENAME")/../.." && pwd)"

setup() {
  export HOME="$BATS_TEST_TMPDIR/home"
  mkdir -p "$HOME"
  export NO_COLOR=1
  unset IGNORE_PKG_DB AUR_HELPER AUR_HELPER_OVERRIDE USE_AUR

  STUBS="$BATS_TEST_TMPDIR/bin"
  mkdir -p "$STUBS"
  export APT_LOG="$BATS_TEST_TMPDIR/apt.log" KNOWN="$BATS_TEST_TMPDIR/known"
  : >"$APT_LOG"

  # sudo just runs the command; nothing here ever touches the real system.
  printf '#!/bin/sh\nexec "$@"\n' >"$STUBS/sudo"
  # Not installed, so every package is a candidate for install.
  printf '#!/bin/sh\nexit 1\n' >"$STUBS/dpkg"
  # Real apt-cache prints nothing (and exits 0) for a name it has never heard of.
  cat >"$STUBS/apt-cache" <<'EOF'
#!/bin/sh
[ "$1" = policy ] || exit 0
if grep -qx -- "$2" "$KNOWN" 2>/dev/null; then
  printf '%s:\n  Installed: (none)\n  Candidate: 1.0\n' "$2"
fi
exit 0
EOF
  cat >"$STUBS/apt" <<'EOF'
#!/bin/sh
echo "$*" >>"$APT_LOG"
[ "$1" = update ] && exit 0
for a in "$@"; do
  if [ "$a" = zz-bad ]; then
    echo "E: Package 'zz-bad' has no installation candidate" >&2
    exit 100
  fi
done
exit 0
EOF
  chmod +x "$STUBS"/*
  export PATH="$STUBS:$PATH"

  export PKG_LIST="$BATS_TEST_TMPDIR/pkgs.txt"
  LOG="$BATS_TEST_TMPDIR/csi.log"
}

# csi <args...>: run the installer against the test list, stdin closed.
csi() { cd "$REPO_DIR" && run ./install.sh --log "$LOG" "$@" </dev/null; }

@test "apt: a name apt has never heard of is skipped, not passed to apt install" {
  printf '# T\nzz-good\nzz-ghost\n' >"$PKG_LIST"
  echo zz-good >"$KNOWN"
  csi --yes --pm apt --groups T
  [ "$status" -eq 0 ]
  grep -q 'install -y zz-good' "$APT_LOG"
  ! grep -q 'zz-ghost' "$APT_LOG"
  [[ "$output" == *"Packages not found in repos and skipped: zz-ghost"* ]]
}

@test "apt: a package whose candidate is (none) is skipped" {
  printf '# T\nzz-good\nzz-virtual\n' >"$PKG_LIST"
  echo zz-good >"$KNOWN"
  # A virtual package: apt knows the name but has nothing to install.
  cat >"$STUBS/apt-cache" <<'EOF'
#!/bin/sh
[ "$1" = policy ] || exit 0
case "$2" in
  zz-good) printf '%s:\n  Candidate: 1.0\n' "$2" ;;
  zz-virtual) printf '%s:\n  Installed: (none)\n  Candidate: (none)\n' "$2" ;;
esac
exit 0
EOF
  csi --yes --pm apt --groups T
  ! grep -q 'zz-virtual' "$APT_LOG"
}

@test "apt: bat installs as 'bat', not 'batcat' (batcat is only the binary name)" {
  printf '# T\nbat\n' >"$PKG_LIST"
  # IGNORE_PKG_DB=1: ignore what the host happens to have installed
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm apt --groups T
  [ "$status" -eq 0 ]
  grep -q 'apt install -y bat ' "$LOG"
  ! grep -q 'batcat' "$LOG"
}

@test "a failed batch retries one by one, installs the rest and names the culprit" {
  printf '# T\nzz-a\nzz-bad\nzz-b\n' >"$PKG_LIST"
  printf 'zz-a\nzz-bad\nzz-b\n' >"$KNOWN"
  csi --yes --pm apt --groups T
  [ "$status" -eq 5 ]
  # the batch, then each package alone
  grep -q 'install -y zz-a zz-bad zz-b' "$APT_LOG"
  grep -q 'install -y zz-a *$' "$APT_LOG"
  grep -q 'install -y zz-b *$' "$APT_LOG"
  [[ "$output" == *"Failed packages: zz-bad"* ]]
  grep -q 'Failed to install: zz-bad' "$LOG"
}

@test "install failures keep their reason in the log as timestamped lines" {
  printf '# T\nzz-bad\n' >"$PKG_LIST"
  echo zz-bad >"$KNOWN"
  csi --yes --pm apt --groups T
  [ "$status" -eq 5 ]
  grep -Eq "^[0-9T:Z-]+ +\| E: Package 'zz-bad' has no installation candidate" "$LOG"
  grep -q 'FAILED (exit 100)' "$LOG"
}

@test "a clean run still exits 0" {
  printf '# T\nzz-a\n' >"$PKG_LIST"
  echo zz-a >"$KNOWN"
  csi --yes --pm apt --groups T
  [ "$status" -eq 0 ]
}

@test "pacman: one sync/upgrade per run, then -S --needed per group" {
  printf '# A\nzz-1\n# B\nzz-2\n' >"$PKG_LIST"
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm pacman --no-aur
  [ "$status" -eq 0 ]
  [ "$(grep -c '^[0-9T:Z-]* DRY-RUN: sudo pacman -Syu --noconfirm *$' "$LOG")" -eq 1 ]
  grep -q 'DRY-RUN: sudo pacman -S --needed --noconfirm zz-1' "$LOG"
  grep -q 'DRY-RUN: sudo pacman -S --needed --noconfirm zz-2' "$LOG"
  # no group install may carry -Syu any more
  ! grep -q 'pacman -Syu --noconfirm zz' "$LOG"
}

@test "pacman: names that differ from the list are mapped" {
  printf '# T\npkg-config\nnetcat\nlibreoffice\n' >"$PKG_LIST"
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm pacman --no-aur --groups T
  grep -q 'pkgconf openbsd-netcat libreoffice-fresh' "$LOG"
}

# menu <stdin text>: drive the interactive menu on pacman with a pretend "no helper"
# (an override that does not exist hides whatever the host really has).
menu() {
  cd "$REPO_DIR"
  run bash -c "printf '$1' | AUR_HELPER=no-such-helper IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm pacman --log '$LOG'"
}

@test "pacman: the front page of the menu lists the AUR helper first" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '0\n'
  [ "$status" -eq 0 ]
  # first data row is ID 1 = AUR Helper, before the first package group
  row=$(printf '%s\n' "$output" | grep -n -E '│ +1 │' | head -1)
  [[ "$row" == *"AUR Helper (yay/paru)"* ]]
  [[ "$output" == *"│  2 │ T"* ]]
}

@test "pacman: choosing the AUR row and yay builds yay-bin from the AUR" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '1\n1\n0\n'
  [ "$status" -eq 0 ]
  grep -q 'DRY-RUN: sudo pacman -S --needed --noconfirm git base-devel' "$LOG"
  grep -q 'git clone --depth 1 https://aur.archlinux.org/yay-bin.git' "$LOG"
  grep -q 'makepkg -si --noconfirm' "$LOG"
}

@test "pacman: choosing paru builds paru-bin" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '1\n2\n0\n'
  grep -q 'aur.archlinux.org/paru-bin.git' "$LOG"
}

@test "pacman: cancelling the helper prompt builds nothing" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '1\n0\n0\n'
  ! grep -q 'aur.archlinux.org' "$LOG"
}

@test "pacman: with a helper present the row reads done and nothing is rebuilt" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  printf '#!/bin/sh\nexit 0\n' >"$STUBS/yay"; chmod +x "$STUBS/yay"
  cd "$REPO_DIR"
  run bash -c "printf '1\n0\n' | IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm pacman --log '$LOG'"
  [[ "$output" == *"AUR Helper (yay/paru)"* ]]
  [[ "$output" == *"already installed: yay"* ]]
  ! grep -q 'aur.archlinux.org' "$LOG"
}

@test "there is no --install-aur-helper flag" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  csi --dry-run --yes --pm pacman --install-aur-helper yay
  ! grep -q 'aur.archlinux.org' "$LOG"
}

@test "the AUR row is hidden on apt and with --no-aur" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  cd "$REPO_DIR"
  run bash -c "echo 0 | IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm apt --log '$LOG'"
  [[ "$output" != *"AUR Helper"* ]]
  run bash -c "echo 0 | IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm pacman --no-aur --log '$LOG'"
  [[ "$output" != *"AUR Helper"* ]]
}

@test "main installer: choosing bat also installs bat-extras" {
  printf '# T\nbat\nzz-1\n' >"$PKG_LIST"
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm apt --groups T
  [ "$(grep -c '^[0-9T:Z-]* DRY-RUN: sudo apt install.*bat-extras' "$LOG")" -eq 1 ]
}

@test "main installer: bat-extras is not duplicated, and does not pull in bat" {
  printf '# T\nbat\nbat-extras\n# U\nbat-extras\n' >"$PKG_LIST"
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm apt --groups T
  [ "$(grep 'DRY-RUN: sudo apt install' "$LOG" | grep -o 'bat-extras' | wc -l)" -eq 1 ]
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm apt --groups U
  ! grep 'DRY-RUN: sudo apt install' "$LOG" | tail -1 | grep -Eq ' bat( |$)'
}
