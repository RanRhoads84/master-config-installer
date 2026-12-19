#!/usr/bin/env bash
# functions/modularshell.sh — install ModularShell bash configuration
# Sourceable by install.sh or runnable standalone.

if [[ "${BASH_SOURCE[0]}" == "${0}" ]]; then
    _REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
    DRY_RUN=0
    ASSUME_YES=0
    PM=$(
        if command -v apt >/dev/null 2>&1; then echo apt
        elif command -v dnf >/dev/null 2>&1; then echo dnf
        elif command -v pacman >/dev/null 2>&1; then echo pacman
        elif command -v zypper >/dev/null 2>&1; then echo zypper
        else echo unknown; fi
    )
    case "$PM" in
        apt)    PM_INSTALL_CMD="sudo apt install -y" ;;
        dnf)    PM_INSTALL_CMD="sudo dnf install -y" ;;
        pacman) PM_INSTALL_CMD="sudo pacman -Syu --noconfirm" ;;
        zypper) PM_INSTALL_CMD="sudo zypper install -y" ;;
        *)      PM_INSTALL_CMD="" ;;
    esac
    # shellcheck source=../libs/aur_helper.bash
    [ -f "$_REPO_ROOT/libs/aur_helper.bash" ] && source "$_REPO_ROOT/libs/aur_helper.bash" && apply_aur_helper "$PM"
    log() { printf "%s %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$1"; }
    run_cmd() {
        log "RUN: $*"
        [[ "$DRY_RUN" -eq 1 ]] && { log "DRY-RUN: $*"; return 0; }
        bash -c "$*"
    }
else
    _REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
fi

# The install itself lives in modularshell/install.sh (single implementation).
# This wrapper keeps the main installer's prompt, dry-run and summary behavior.
do_modularshell() {
    local ans
    if [ "$ASSUME_YES" -eq 1 ]; then
        ans=y
    else
        read -r -p "Install ModularShell bash configuration? [Y/n] " ans || true
        ans=${ans:-y}
    fi
    if [[ ! "$ans" =~ ^[Yy] ]]; then
        log "Skipped ModularShell install"
        declare -f _summary_record >/dev/null 2>&1 && _summary_record "ModularShell" "skipped"
        return
    fi

    # --yes: no prompts at all. Otherwise the confirmation was just answered, so
    # skip it but keep the optional tool prompts.
    local flag=--no-confirm
    [ "$ASSUME_YES" -eq 1 ] && flag=--yes

    log "Installing ModularShell"
    # PM_INSTALL_CMD already knows about the AUR helper on Arch.
    if run_cmd "MODULARSHELL_INSTALL_CMD='${PM_INSTALL_CMD:-}' '$_REPO_ROOT/modularshell/install.sh' $flag"; then
        log "ModularShell install complete"
        declare -f _summary_record >/dev/null 2>&1 && _summary_record "ModularShell" "installed"
    else
        declare -f _summary_record >/dev/null 2>&1 && _summary_record "ModularShell" "failed" "see log"
    fi
    return 0  # the `declare -f ... &&` above fails when run standalone, without summary.sh
}

[[ "${BASH_SOURCE[0]}" == "${0}" ]] && do_modularshell
