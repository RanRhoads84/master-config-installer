#!/usr/bin/env bash
# ModularShell Installation Script

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Configuration
MODULARSHELL_DIR="$HOME/.config/bash"
CONFIG_BACKUP_DIR="$HOME/.config/bash.backup.$(date +%Y%m%d_%H%M%S)"

# Print colored message
print_msg() {
    echo -e "${2}${1}${NC}"
}

# Print header
print_header() {
    echo
    print_msg "✨ ModularShell Installer" "$YELLOW"
    print_msg "==========================" "$YELLOW"
    echo
}

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Set INSTALL_CMD for the detected package manager; return 1 if none found
_get_install_cmd() {
    if command_exists apt; then
        INSTALL_CMD="sudo apt install -y"
    elif command_exists dnf; then
        INSTALL_CMD="sudo dnf install -y"
    elif command_exists pacman; then
        INSTALL_CMD="sudo pacman -S --noconfirm"
    elif command_exists zypper; then
        INSTALL_CMD="sudo zypper install -y"
    else
        INSTALL_CMD=""
        return 1
    fi
}

# Fail before anything is moved, so a bad checkout cannot leave the user
# without a ~/.bashrc.
check_sources() {
    if [ ! -d "bash" ] || [ ! -f "bashrc.example" ]; then
        print_msg "   ❌ Error: ModularShell files not found!" "$RED"
        print_msg "   Please run the installer from the cloned modularshell directory" "$YELLOW"
        exit 1
    fi
}

# Move (not copy) the existing config into one backup folder:
#   ~/.config/bash.backup.<timestamp>/      the old ~/.config/bash
#   ~/.config/bash.backup.<timestamp>/.bashrc.home   the old ~/.bashrc
# ~/.bashrc.local is never touched. The home .bashrc gets its own name because
# an old ~/.config/bash can hold a .bashrc copy of its own.
backup_existing() {
    if [ -d "$MODULARSHELL_DIR" ] || [ -f "$HOME/.bashrc" ]; then
        print_msg "📦 Backing up existing configuration..." "$BLUE"

        if [ -d "$MODULARSHELL_DIR" ]; then
            mv "$MODULARSHELL_DIR" "$CONFIG_BACKUP_DIR"
        else
            mkdir -p "$CONFIG_BACKUP_DIR"
        fi
        if [ -f "$HOME/.bashrc" ]; then
            mv "$HOME/.bashrc" "$CONFIG_BACKUP_DIR/.bashrc.home"
        fi
        print_msg "   ✓ Moved existing config to $CONFIG_BACKUP_DIR" "$GREEN"
    fi
}

install_modularshell() {
    print_msg "🚀 Installing ModularShell..." "$BLUE"
    
    # Check if required files exist
    if [ ! -d "bash" ] || [ ! -f "bashrc.example" ]; then
        print_msg "   ❌ Error: ModularShell files not found!" "$RED"
        print_msg "   Please run the installer from the cloned modularshell directory" "$YELLOW"
        exit 1
    fi
    
    # Create config directory
    mkdir -p "$MODULARSHELL_DIR/functions" "$MODULARSHELL_DIR/libs"
    # Clean up files removed in newer versions before copying (motd.bash was folded into bashrc.example)
    rm -f "$MODULARSHELL_DIR/motd.bash"
    # Copy configuration files (bat.bash is deployed conditionally by install_bat_support)
    cp -r bash/* "$MODULARSHELL_DIR/"
    rm -f "$MODULARSHELL_DIR/bat.bash"
    print_msg "   ✓ Copied configuration files" "$GREEN"
    if [ -d "../libs" ]; then
        cp -r ../libs/* "$MODULARSHELL_DIR/libs/"
        print_msg "   ✓ Copied library files" "$GREEN"
    else
        print_msg "   ⚠ Library files not found; skipping" "$YELLOW"
    fi

    # Install main bashrc
    cp bashrc.example "$HOME/.bashrc"
    print_msg "   ✓ Installed .bashrc" "$GREEN"

    # ~/.bashrc.local holds machine-specific settings and API keys: seed it from
    # the template once, never overwrite it.
    if [ ! -e "$HOME/.bashrc.local" ] && [ -f bashrc.local.example ]; then
        cp bashrc.local.example "$HOME/.bashrc.local"
        print_msg "   ✓ Created ~/.bashrc.local from template" "$GREEN"
    fi
}

# Deploy bat.bash to the installed config directory
_deploy_bat_config() {
    if [ -f "bash/bat.bash" ]; then
        cp "bash/bat.bash" "$MODULARSHELL_DIR/bat.bash"
        print_msg "   ✓ bat config deployed (~/.config/bash/bat.bash)" "$GREEN"
    else
        print_msg "   ⚠ bash/bat.bash not found — skipping config deploy" "$YELLOW"
    fi
}

# Check for bat/bat-extras and offer to install if missing; deploy bat.bash when present
install_bat_support() {
    echo
    if command_exists bat; then
        print_msg "   ✓ bat already installed" "$GREEN"
        _deploy_bat_config
        return 0
    fi

    local reply
    if [[ -t 0 ]]; then
        read -p "$(echo -e ${YELLOW}Would you like to install bat for syntax-highlighted file viewing? \(y/N\): ${NC})" -n 1 -r reply
    elif (: </dev/tty) 2>/dev/null; then
        read -p "$(echo -e ${YELLOW}Would you like to install bat for syntax-highlighted file viewing? \(y/N\): ${NC})" -n 1 -r reply </dev/tty
    else
        print_msg "   ℹ Skipping bat install (no terminal available)" "$YELLOW"
        return
    fi
    echo

    [[ ! $reply =~ ^[Yy]$ ]] && { print_msg "   ℹ Skipping bat install" "$YELLOW"; return; }

    local INSTALL_CMD
    if ! _get_install_cmd; then
        print_msg "   ⚠ Could not detect package manager — skipping bat install" "$YELLOW"
        return
    fi

    print_msg "📦 Installing bat..." "$BLUE"
    local installed=0
    if command_exists pacman; then
        # bat-extras is in the Arch extra repo alongside bat
        if $INSTALL_CMD bat bat-extras; then
            print_msg "   ✓ bat + bat-extras installed" "$GREEN"
            installed=1
        else
            print_msg "   ⚠ bat install failed" "$YELLOW"
        fi
    else
        # apt/dnf/zypper: bat-extras not in standard repos
        if $INSTALL_CMD bat; then
            print_msg "   ✓ bat installed" "$GREEN"
            installed=1
        else
            print_msg "   ⚠ bat install failed" "$YELLOW"
        fi
    fi

    [ "$installed" -eq 1 ] && _deploy_bat_config
}

install_man_page() {
    local man_source="man/man7/modularshell.7"
    local man_dir="$HOME/.local/share/man/man7"

    if [ ! -f "$man_source" ]; then
        print_msg "   ! Manual page not found: $man_source" "$YELLOW"
        return
    fi

    mkdir -p "$man_dir"
    cp "$man_source" "$man_dir/"
    print_msg "   Installed manual page (man modularshell)" "$GREEN"

    if command_exists mandb; then
        mandb -q "$HOME/.local/share/man" >/dev/null 2>&1 || true
    fi
}

# Install optional dependencies
install_dependencies() {
    echo
    # Use /dev/tty to read from terminal even when piped
    if [[ -t 0 ]]; then
        # Normal interactive mode
        read -p "$(echo -e ${YELLOW}Would you like to install recommended tools? [fzf, ripgrep] \(y/N\): ${NC})" -n 1 -r
    elif (: </dev/tty) 2>/dev/null; then
        # Piped mode but terminal available
        read -p "$(echo -e ${YELLOW}Would you like to install recommended tools? [fzf, ripgrep] \(y/N\): ${NC})" -n 1 -r </dev/tty
    else
        # No terminal available at all (like in CI/CD)
        print_msg "   ℹ Skipping optional tools (no terminal available)" "$YELLOW"
        return
    fi
    echo
    
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        print_msg "📦 Installing recommended tools..." "$BLUE"
        
        # Same detection as install_bat_support (apt, dnf, pacman, zypper)
        local INSTALL_CMD
        if ! _get_install_cmd; then
            print_msg "   ⚠ Could not detect package manager" "$YELLOW"
            return
        fi

        # Install fzf
        if ! command_exists fzf; then
            print_msg "   Installing fzf..." "$BLUE"
            $INSTALL_CMD fzf
        else
            print_msg "   ✓ fzf already installed" "$GREEN"
        fi
        
        # Install ripgrep
        if ! command_exists rg; then
            print_msg "   Installing ripgrep..." "$BLUE"
            $INSTALL_CMD ripgrep
        else
            print_msg "   ✓ ripgrep already installed" "$GREEN"
        fi
        
        # Try to install eza (might not be available in all repos)
        if ! command_exists eza && ! command_exists exa; then
            print_msg "   Installing eza/exa..." "$BLUE"
            $INSTALL_CMD eza 2>/dev/null || $INSTALL_CMD exa 2>/dev/null || print_msg "   ⚠ eza/exa not available" "$YELLOW"
        else
            print_msg "   ✓ eza/exa already installed" "$GREEN"
        fi
    fi
}

# Main installation
main() {
    print_header
    
    # Check bash version
    if [ "${BASH_VERSION%%.*}" -lt 4 ]; then
        print_msg "⚠ Warning: Bash version 4+ recommended (you have $BASH_VERSION)" "$YELLOW"
    fi
    
    # Skip confirmation if called with --yes flag or from another installer
    if [[ "$1" != "--yes" ]] && [[ -z "$SKIP_CONFIRMATION" ]]; then
        # Confirm installation
        echo "This will install ModularShell to $MODULARSHELL_DIR"
        echo "Your existing ~/.config/bash and ~/.bashrc will be moved to a timestamped backup folder."
        echo
        read -p "$(echo -e ${YELLOW}Continue with installation? \(y/N\): ${NC})" -n 1 -r
        echo
        
        if [[ ! $REPLY =~ ^[Yy]$ ]]; then
            print_msg "Installation cancelled" "$RED"
            exit 1
        fi
    fi
    
    # Run installation steps
    check_sources
    backup_existing
    install_modularshell
    install_man_page
    install_dependencies
    install_bat_support
    
    # Success message
    echo
    print_msg "✨ ModularShell installed successfully!" "$GREEN"
    echo
    print_msg "To get started:" "$BLUE"
    print_msg "  1. Reload your shell: source ~/.bashrc" "$NC"
    print_msg "  2. Check the README for full documentation" "$NC"
    echo
    print_msg "Enjoy your ModularShell experience!" "$YELLOW"
}

# Run main function
main "$@"
