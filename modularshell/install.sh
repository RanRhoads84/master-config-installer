#!/usr/bin/env bash
# ModularShell installer. Run it directly, or through the main installer, which
# calls it from functions/modularshell.sh (there is only this one implementation).
#
#   ./install.sh [--yes] [--no-confirm] [--dry-run]
#     --yes         no prompts at all: confirm, and decline the optional tool installs
#     --no-confirm  skip only the "Continue?" confirmation (optional prompts stay)
#     --dry-run     print what would change and change nothing
#   MODULARSHELL_INSTALL_CMD overrides the package install command, e.g. the main
#   installer passes its AUR-helper aware one.
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

RED='\033[0;31m' GREEN='\033[0;32m' YELLOW='\033[1;33m' BLUE='\033[0;34m' NC='\033[0m'

MODULARSHELL_DIR="$HOME/.config/bash"
CONFIG_BACKUP_DIR="$HOME/.config/bash.backup.$(date +%Y%m%d_%H%M%S)"
ASSUME_YES=0 NO_CONFIRM=0 DRY_RUN=0
[[ -n "${SKIP_CONFIRMATION:-}" ]] && NO_CONFIRM=1

msg() { printf '%b%s%b\n' "$2" "$1" "$NC"; }

# Run a mutating command, or only print it with --dry-run.
run() {
  if ((DRY_RUN)); then
    msg "   [dry-run] $*" "$YELLOW"
  else
    "$@"
  fi
}

command_exists() { command -v "$1" >/dev/null 2>&1; }

# ask_yn PROMPT: succeeds on "y". --yes and "no terminal at all" both mean no.
# /dev/tty can exist yet be unopenable (CI, ssh -T), so probe by opening it.
ask_yn() {
  local reply=""
  ((ASSUME_YES)) && return 1
  if [[ -t 0 ]]; then
    read -r -p "$1 (y/N): " -n 1 reply || true
  elif (: </dev/tty) 2>/dev/null; then
    read -r -p "$1 (y/N): " -n 1 reply </dev/tty || true
  else
    msg "   ℹ Skipping: $1 (no terminal available)" "$YELLOW"
    return 1
  fi
  echo
  [[ $reply =~ ^[Yy]$ ]]
}

# Sets the INSTALL array (command words); returns 1 when no package manager is found.
set_install_cmd() {
  local cmd
  if [[ -n "${MODULARSHELL_INSTALL_CMD:-}" ]]; then
    cmd="$MODULARSHELL_INSTALL_CMD"
  elif command_exists apt; then cmd="sudo apt install -y"
  elif command_exists dnf; then cmd="sudo dnf install -y"
  elif command_exists pacman; then cmd="sudo pacman -S --needed --noconfirm"
  elif command_exists zypper; then cmd="sudo zypper install -y"
  else return 1
  fi
  read -r -a INSTALL <<<"$cmd"
}

# Fail before anything is moved, so a bad checkout cannot leave the user
# without a ~/.bashrc.
check_sources() {
  if [[ ! -d bash || ! -f bashrc.example ]]; then
    msg "   ❌ Error: ModularShell files not found next to the installer." "$RED"
    exit 1
  fi
}

# Move (not copy) the existing config into one backup folder:
#   ~/.config/bash.backup.<ts>/               the old ~/.config/bash
#   ~/.config/bash.backup.<ts>/.bashrc.home   the old ~/.bashrc
# ~/.bashrc.local is never touched. The home .bashrc gets its own name because
# an old ~/.config/bash can hold a .bashrc copy of its own.
backup_existing() {
  [[ -d "$MODULARSHELL_DIR" || -f "$HOME/.bashrc" ]] || return 0
  msg "📦 Backing up existing configuration..." "$BLUE"
  if [[ -d "$MODULARSHELL_DIR" ]]; then
    run mv "$MODULARSHELL_DIR" "$CONFIG_BACKUP_DIR"
  else
    run mkdir -p "$CONFIG_BACKUP_DIR"
  fi
  [[ ! -f "$HOME/.bashrc" ]] || run mv "$HOME/.bashrc" "$CONFIG_BACKUP_DIR/.bashrc.home"
  msg "   ✓ Moved existing config to $CONFIG_BACKUP_DIR" "$GREEN"
}

install_files() {
  msg "🚀 Installing ModularShell..." "$BLUE"
  run mkdir -p "$MODULARSHELL_DIR/functions" "$MODULARSHELL_DIR/libs"
  # bat.bash is deployed conditionally by install_bat_support.
  run cp -R bash/. "$MODULARSHELL_DIR/"
  run rm -f "$MODULARSHELL_DIR/bat.bash"
  msg "   ✓ Copied configuration files" "$GREEN"
  if [[ -d ../libs ]]; then
    run cp -R ../libs/. "$MODULARSHELL_DIR/libs/"
    msg "   ✓ Copied library files" "$GREEN"
  else
    msg "   ⚠ Library files not found; skipping" "$YELLOW"
  fi
  run cp bashrc.example "$HOME/.bashrc"
  msg "   ✓ Installed .bashrc" "$GREEN"
  # ~/.bashrc.local holds machine-specific settings and API keys: seed it from
  # the template once, never overwrite it.
  if [[ ! -e "$HOME/.bashrc.local" && -f bashrc.local.example ]]; then
    run cp bashrc.local.example "$HOME/.bashrc.local"
    msg "   ✓ Created ~/.bashrc.local from template" "$GREEN"
  fi
}

install_man_page() {
  local src=man/man7/modularshell.7 dir="$HOME/.local/share/man/man7"
  [[ -f "$src" ]] || { msg "   ! Manual page not found: $src" "$YELLOW"; return 0; }
  run mkdir -p "$dir"
  run cp "$src" "$dir/"
  command_exists mandb && { run mandb -q "$HOME/.local/share/man" || true; }
  msg "   ✓ Installed manual page (man modularshell)" "$GREEN"
}

# Offer fzf, ripgrep and eza; already-installed tools are skipped.
install_tools() {
  ask_yn "Install recommended tools? [fzf, ripgrep, eza]" || return 0
  set_install_cmd || { msg "   ⚠ Could not detect package manager" "$YELLOW"; return 0; }
  msg "📦 Installing recommended tools..." "$BLUE"
  command_exists fzf || run "${INSTALL[@]}" fzf
  command_exists rg || run "${INSTALL[@]}" ripgrep
  # eza is not in every repo; fall back to exa, and never fail the install over it.
  if ! command_exists eza && ! command_exists exa; then
    run "${INSTALL[@]}" eza 2>/dev/null || run "${INSTALL[@]}" exa 2>/dev/null ||
      msg "   ⚠ eza/exa not available" "$YELLOW"
  fi
}

# install_pkgs <pkg...>: install with the detected package manager. Warns and
# returns 1 on failure instead of aborting the whole installer.
install_pkgs() {
  if ! set_install_cmd; then
    msg "   ⚠ Could not detect package manager" "$YELLOW"
    return 1
  fi
  if ! run "${INSTALL[@]}" "$@"; then
    msg "   ⚠ $* install failed" "$YELLOW"
    return 1
  fi
}

# bat.bash only makes sense with bat installed: deploy it when bat is present,
# or after offering to install it. bat.bash runs batman (from bat-extras) at
# shell start, so bat-extras is installed whenever bat is, without asking. It is
# a separate command so a distro that does not package it cannot sink bat.
install_bat_support() {
  if ! command_exists bat; then
    ask_yn "Install bat for syntax-highlighted file viewing?" || return 0
    install_pkgs bat || return 0
  fi
  if ! command_exists batman; then
    install_pkgs bat-extras ||
      msg "   ⚠ bat-extras is not available here; batman will be missing" "$YELLOW"
  fi
  # Without bat there is nothing for bat.bash to configure (dry-run never installs).
  if ! ((DRY_RUN)) && ! command_exists bat; then
    return 0
  fi
  if [[ -f bash/bat.bash ]]; then
    run cp bash/bat.bash "$MODULARSHELL_DIR/bat.bash"
    msg "   ✓ bat config deployed (~/.config/bash/bat.bash)" "$GREEN"
  fi
}

main() {
  local arg
  for arg in "$@"; do
    case "$arg" in
      --yes | -y | --assume-yes) ASSUME_YES=1 ;;
      --no-confirm) NO_CONFIRM=1 ;;
      --dry-run) DRY_RUN=1 ;;
      -h | --help) sed -n '2,10p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
      *) msg "Unknown option: $arg" "$RED"; exit 2 ;;
    esac
  done

  msg "✨ ModularShell Installer" "$YELLOW"
  ((${BASH_VERSION%%.*} >= 4)) || msg "⚠ Bash 4+ recommended (you have $BASH_VERSION)" "$YELLOW"

  if ! ((ASSUME_YES || NO_CONFIRM)); then
    echo "This will install ModularShell to $MODULARSHELL_DIR"
    echo "Your existing ~/.config/bash and ~/.bashrc will be moved to a timestamped backup folder."
    ask_yn "Continue with installation?" || { msg "Installation cancelled" "$RED"; exit 1; }
  fi

  check_sources
  backup_existing
  install_files
  install_man_page
  install_tools
  install_bat_support

  echo
  if ((DRY_RUN)); then
    msg "Dry run complete; nothing was changed." "$YELLOW"
  else
    msg "✨ ModularShell installed successfully!" "$GREEN"
    msg "Reload your shell with: source ~/.bashrc" "$BLUE"
  fi
}

# Run only when executed, so the tests can source this file and call functions.
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
  main "$@"
fi
