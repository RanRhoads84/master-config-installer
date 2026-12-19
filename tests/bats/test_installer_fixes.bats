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

@test "menu order: ModularShell, Vim Config, the AUR helper, then the package groups" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '0\n'
  [ "$status" -eq 0 ]
  rows=$(printf '%s\n' "$output" | grep -E '│ +[0-9]+ │' | head -4)
  [[ "$(sed -n 1p <<<"$rows")" == *"│  1 │ ModularShell"* ]]
  [[ "$(sed -n 2p <<<"$rows")" == *"│  2 │ Vim Config"* ]]
  [[ "$(sed -n 3p <<<"$rows")" == *"│  3 │ AUR Helper (yay/paru)"* ]]
  [[ "$(sed -n 4p <<<"$rows")" == *"│  4 │ T"* ]]
  # and they are not repeated under Setup & Configuration
  [ "$(printf '%s\n' "$output" | grep -cE '│ +[0-9]+ │ ModularShell')" -eq 1 ]
}

@test "menu: choosing 1 runs ModularShell and 2 runs Vim Config" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '1\n\n2\n\n0\n'
  [ "$status" -eq 0 ]
  grep -q 'modularshell/install.sh' "$LOG"
  grep -q 'vim-config' "$LOG"
}

@test "pacman: choosing the AUR row and yay builds yay-bin from the AUR" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '3\n1\n0\n'
  [ "$status" -eq 0 ]
  grep -q 'DRY-RUN: sudo pacman -S --needed --noconfirm git base-devel' "$LOG"
  grep -q 'git clone --depth 1 https://aur.archlinux.org/yay-bin.git' "$LOG"
  grep -q 'makepkg -si --noconfirm' "$LOG"
}

@test "pacman: choosing paru builds paru-bin" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '3\n2\n0\n'
  grep -q 'aur.archlinux.org/paru-bin.git' "$LOG"
}

@test "pacman: cancelling the helper prompt builds nothing" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  menu '3\n0\n0\n'
  ! grep -q 'aur.archlinux.org' "$LOG"
}

@test "pacman: with a helper present the row reads done and nothing is rebuilt" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  printf '#!/bin/sh\nexit 0\n' >"$STUBS/yay"; chmod +x "$STUBS/yay"
  cd "$REPO_DIR"
  run bash -c "printf '3\n0\n' | IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm pacman --log '$LOG'"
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

# menu_apt <stdin>: drive the real (non-dry-run) menu on apt with the stubs.
menu_apt() {
  cd "$REPO_DIR"
  run bash -c "printf '$1' | TERM=dumb ./install.sh --pm apt --log '$LOG'"
}

@test "menu: a failed package is reported at once, with the reason, and waits for Enter" {
  printf '# T\nzz-a\nzz-bad\n' >"$PKG_LIST"
  printf 'zz-a\nzz-bad\n' >"$KNOWN"
  # group 1, install all, Enter at the pause, then quit
  menu_apt '3\nall\n\n0\n'
  [[ "$output" == *"1 failed"* ]]
  [[ "$output" == *"zz-bad"*"has no installation candidate"* ]]
  [[ "$output" == *"Press Enter to return to the menu"* ]]
  # the report comes before the menu is drawn again
  report_line=$(printf '%s\n' "$output" | grep -n 'Press Enter to return' | head -1 | cut -d: -f1)
  redraw_line=$(printf '%s\n' "$output" | grep -n 'ModularConfig Suite Installer' | sed -n 2p | cut -d: -f1)
  # piped input echoes no newline, so the prompt and the redrawn header can share a line
  [ "$report_line" -le "$redraw_line" ]
}

@test "menu: the pause really waits (the next input line is consumed by it)" {
  printf '# T\nzz-bad\n' >"$PKG_LIST"
  echo zz-bad >"$KNOWN"
  # No Enter line: the "0" is eaten by the pause, so the menu sees EOF, not "quit".
  menu_apt '3\nall\n0\n'
  [[ "$output" == *"Input stream ended; exiting menu"* || "$output" == *"Input stream ended"* ]]
}

@test "menu: a clean install does not stop" {
  printf '# T\nzz-a\n' >"$PKG_LIST"
  echo zz-a >"$KNOWN"
  menu_apt '3\nall\n0\n'
  [[ "$output" != *"Press Enter to return"* ]]
  [[ "$output" != *"failed"* || "$output" == *"0 failed"* ]]
}

@test "menu: an unavailable package is reported too" {
  printf '# T\nzz-a\nzz-ghost\n' >"$PKG_LIST"
  echo zz-a >"$KNOWN"
  menu_apt '3\nall\n\n0\n'
  [[ "$output" == *"not available in the repos"* ]]
  [[ "$output" == *"zz-ghost"* ]]
  [[ "$output" == *"Press Enter to return to the menu"* ]]
}

# as_root: pretend to be uid 0 (the tests never really are).
as_root() {
  printf '#!/bin/sh\nif [ "$1" = -u ]; then echo 0; else exec /usr/bin/id "$@"; fi\n' >"$STUBS/id"
  chmod +x "$STUBS/id"
}
have_yay() { printf '#!/bin/sh\nexit 0\n' >"$STUBS/yay"; chmod +x "$STUBS/yay"; }

@test "pacman as root: yay is not used (it refuses to run as root); plain pacman is" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  have_yay; as_root
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm pacman --groups T
  [ "$status" -eq 0 ]
  grep -q 'DRY-RUN: sudo pacman -S --needed --noconfirm zz-1' "$LOG"
  ! grep -q 'yay -S' "$LOG"
  grep -q 'Running as root: yay/paru refuse to run as root' "$LOG"
}

@test "pacman as a normal user: an installed yay is still used" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  have_yay
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm pacman --groups T
  grep -q 'DRY-RUN: yay -S --needed --noconfirm zz-1' "$LOG"
}

@test "pacman as root: the menu does not offer an AUR helper it cannot build" {
  printf '# T\nzz-1\n' >"$PKG_LIST"
  as_root
  cd "$REPO_DIR"
  run bash -c "echo 0 | AUR_HELPER=no-such-helper IGNORE_PKG_DB=1 TERM=dumb ./install.sh --dry-run --pm pacman --log '$LOG'"
  [[ "$output" != *"AUR Helper (yay/paru)"* ]]
}

@test "pacman: names gone from the Arch repos map to their replacements" {
  printf '# T\natk\ngdk-pixbuf\nmysql\nredis\nmongodb\nwireshark\ng++\ngpg\nsqlite3\n' >"$PKG_LIST"
  IGNORE_PKG_DB=1 csi --dry-run --yes --pm pacman --no-aur --groups T
  grep -q 'pacman -S --needed --noconfirm at-spi2-core gdk-pixbuf2 mariadb valkey mongodb-bin wireshark-qt gcc gnupg sqlite ' "$LOG"
}

@test "log lines list package names on one line (IFS is newline in the installer)" {
  printf '# T\nzz-bad\nzz-gone\n' >"$PKG_LIST"
  printf 'zz-bad\n' >"$KNOWN"
  csi --yes --pm apt --groups T
  grep -q 'skipped: zz-gone$' "$LOG"
  printf '# T\nzz-gone\nzz-gone2\n' >"$PKG_LIST"
  csi --yes --pm apt --groups T
  grep -q 'for: zz-gone zz-gone2$' "$LOG"
}

@test "Ctrl+C stops the run: no later package is blamed, exit is 130" {
  printf '# T\nzz-1\nzz-2\n# U\nzz-3\n' >"$PKG_LIST"
  # pacman: -Syu returns at once, any install hangs until interrupted. Like a real
  # yay it exits 1 on SIGINT instead of dying, which is what fooled the old loop.
  cat >"$STUBS/pacman" <<'EOS'
#!/bin/sh
case "$*" in *-Syu*) exit 0 ;; esac
trap 'echo "Interrupt signal received" >&2; exit 1' INT
sleep 30 &
wait
EOS
  chmod +x "$STUBS/pacman"
  run python3 - "$REPO_DIR" "$LOG" <<'EOS'
import os, signal, subprocess, sys, time
repo, log = sys.argv[1:3]
def child():
    os.setsid()
    signal.signal(signal.SIGINT, signal.SIG_DFL)
env = dict(os.environ, IGNORE_PKG_DB="1")
p = subprocess.Popen(["./install.sh", "--yes", "--pm", "pacman", "--no-aur", "--log", log],
                     cwd=repo, env=env, stdin=subprocess.DEVNULL,
                     stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, preexec_fn=child)
time.sleep(2)
os.killpg(p.pid, signal.SIGINT)
print(p.wait(timeout=15))
EOS
  [ "$status" -eq 0 ]
  [ "$output" = "130" ]
  grep -q 'Interrupted (Ctrl+C)' "$LOG"
  ! grep -q 'Failed to install' "$LOG"
  ! grep -q 'RUN: .*zz-3' "$LOG"
}
