####################################
## System-related functions
###################################
#
# command_exists()
# detect_pkg_mgr()
# pkg_init()
# install_tools()
# psg()
# sysinfo()
#

# Check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Detect package manager
detect_pkg_mgr() {
    # Prefer the “real” system managers first.
    for pm in apt-get dnf zypper pacman apk xbps-install emerge nix-env; do
        if command_exists "$pm"; then
            PKG_MGR="$pm"
            export PKG_MGR
            return 0
        fi
    done
    PKG_MGR="unknown"
    export PKG_MGR
    return 1
}

pkg_init() {
    detect_pkg_mgr >/dev/null 2>&1 || return 1

    case "$PKG_MGR" in
    apk)
        pkg_install() { sudo apk add "$@"; }
        pkg_search() { apk search "$@"; }
        pkg_update() { sudo apk update; }
        pkg_upgrade() { sudo apk upgrade; }
        pkg_remove() { sudo apk del "$@"; }
        pkg_info() { apk info -a "$@"; }
        pkg_uplist() { apk list -u; }
        pkg_autoremove() {
            echo "apk: no direct autoremove equivalent"
            return 1
        }
        ;;
    apt-get)
        pkg_install() { sudo apt-get install -y "$@"; }
        pkg_search() { apt-cache search "$@"; }
        pkg_update() { sudo apt-get update; }
        pkg_upgrade() { sudo apt-get update && sudo apt-get upgrade -y; }
        pkg_remove() { sudo apt-get remove -y "$@"; }
        pkg_info() { apt-cache show "$@"; }
        pkg_uplist() { apt list --upgradable; }
        pkg_autoremove() { sudo apt-get autoremove -y --purge; }
        ;;
    dnf)
        pkg_install() { sudo dnf install -y "$@"; }
        pkg_search() { dnf search "$@"; }
        pkg_update() { sudo dnf check-update || true; }
        pkg_upgrade() { sudo dnf upgrade -y; }
        pkg_remove() { sudo dnf remove -y "$@"; }
        pkg_info() { dnf info "$@"; }
        pkg_uplist() { dnf list --upgrades; }
        pkg_autoremove() { sudo dnf autoremove -y; }
        ;;
    pacman)
        # Detect an AUR helper so install/search/upgrade transparently
        # cover official repos + AUR. Removal stays on pacman because it's
        # local-only and AUR helpers just delegate to pacman -R anyway.
        if command_exists yay; then
            PKG_AUR_HELPER=yay
        elif command_exists paru; then
            PKG_AUR_HELPER=paru
        else
            PKG_AUR_HELPER=""
        fi
        export PKG_AUR_HELPER

        if [ -n "$PKG_AUR_HELPER" ]; then
            # AUR helpers refuse to run as root and elevate internally
            # only when pacman writes are needed — never prefix with sudo.
            pkg_install() { "$PKG_AUR_HELPER" -S --needed --noconfirm "$@"; }
            # Hide maintainer-abandoned AUR results; --color=always keeps colors through the awk pipe.
            pkg_search() { "$PKG_AUR_HELPER" --color=always -Ss "$@" | awk '/^[^[:space:]]/{skip = /\(Orphaned\)/} !skip'; }
            pkg_update() { "$PKG_AUR_HELPER" -Sy; }
            pkg_upgrade() { "$PKG_AUR_HELPER" -Syu --noconfirm; }
            pkg_uplist() { "$PKG_AUR_HELPER" -Qu; }
        else
            pkg_install() { sudo pacman -S --noconfirm "$@"; }
            pkg_search() { pacman -Ss "$@"; }
            pkg_update() { sudo pacman -Sy; }
            pkg_upgrade() { sudo pacman -Syu --noconfirm; }
            pkg_uplist() { pacman -Qu; }
        fi
        # -Si covers repos (+AUR via helper); -Qi catches local-only packages.
        # -Si prints one block per repo carrying the package (e.g. cachyos-extra-v3
        # AND extra); the awk keeps only the first block per Name — repos are
        # printed in priority order, so that's the one pacman would install from.
        # Trade-off: other repos' versions are hidden; use `pacman -Si <pkg>`
        # directly for the full multi-repo view.
        # Output is captured before filtering so a missing package still returns
        # pacman's non-zero exit code instead of awk's 0.
        pkg_info() {
            local pm="${PKG_AUR_HELPER:-pacman}" out
            out=$("$pm" -Si "$@" 2>/dev/null) || out=$("$pm" -Qi "$@") || return
            printf '%s\n' "$out" |
                awk -v RS= -v ORS='\n\n' 'match($0, /\nName[[:space:]]*:[^\n]*/) { n = substr($0, RSTART, RLENGTH) } !seen[n]++'
        }
        pkg_remove() { sudo pacman -R --noconfirm "$@"; }
        pkg_autoremove() { sudo pacman -Rns --noconfirm "$(pacman -Qtdq 2>/dev/null)" 2>/dev/null || true; }
        ;;
    xbps-install)
        pkg_install() { sudo xbps-install -y "$@"; }
        pkg_search() { xbps-query -Rs "$@"; }
        pkg_update() { sudo xbps-install -S; }
        pkg_upgrade() { sudo xbps-install -Su; }
        pkg_remove() { sudo xbps-remove -y "$@"; }
        pkg_info() { xbps-query -RS "$@"; }
        pkg_uplist() { xbps-install -Mun; }
        pkg_autoremove() {
            echo "xbps: autoremove is manual"
            return 1
        }
        ;;
    zypper)
        # Sudo Required
        pkg_install() { sudo zypper install "$@"; }
        pkg_remove() { sudo zypper remove "$@"; }
        pkg_update() { sudo zypper up; } # Updates pkgs

        # Zypper Exclusive
        pkg_refresh() { sudo zypper refresh; }
        pkg_upgrade() { sudo zypper dup "$@"; } # Dist-upgrade
        pkg_newrecs() { sudo zypper install-new-recommends "$@"; }
        # Sudoless commands
        pkg_search() { zypper search "$@"; }
        pkg_info() { zypper info "$@"; }
        # Zypper Exclusive
        pkg_patchs() { zypper pchk; }
        pkg_uplist() { zypper list-updates; }
        ;;
    *)
        return 1
        ;;
    esac #

    # User convenience wrappers
    install() { pkg_install "$@"; }
    remove() { pkg_remove "$@"; }
    search() { pkg_search "$@"; }
    update() { pkg_update; }
    upgrade() { pkg_upgrade "$@"; }
    autoremove() { pkg_autoremove; }
    uplist() { pkg_uplist; }
    info() { pkg_info "$@"; }

    # Zypper Exclusive
    newrecs() { pkg_newrecs "$@"; }
    refresh() { pkg_refresh; }
    patches() { pkg_patchs; }
}

install_tools() {
    local -a pkgs=()

    command_exists fzf || pkgs+=(fzf)
    command_exists rg || pkgs+=(ripgrep)

    if ((${#pkgs[@]} == 0)); then
        echo "install_tools: fzf and ripgrep already installed"
        return 0
    fi

    if ! declare -F pkg_install >/dev/null 2>&1; then
        if ! pkg_init >/dev/null 2>&1; then
            echo "install_tools: no supported package manager detected"
            return 1
        fi
    fi

    pkg_install "${pkgs[@]}"
}
pkg_init

# Process grep with header
psg() {
    if [ -z "$1" ]; then
        echo "Usage: psg <process_name>"
        return 1
    fi
    ps aux | head -1
    ps aux | awk 'NR==1 || tolower($0) ~ tolower(ARGV[1])' "$1"

}

# System information
sysinfo() {
    echo -e "=== System Information ==="
    echo -e "Hostname: $(hostname)"
    echo -e "Kernel: $(uname -r)"
    echo -e "Uptime: $(uptime)"
    echo -e "Memory: $(free -h | awk '/^Mem:/ {print $3 "/" $2}')"
    echo -e "Load: $(uptime | awk -F'load average:' '{print $2}')"
    echo -e "Disk: $(df -h / | awk 'NR==2 {print $3 "/" $2 " (" $5 ")"}')"
}

# System Distro Logo ( requires fastfetch )
print_distro_logo() {
    if command -v fastfetch >/dev/null 2>&1; then
        fastfetch -l arch
        return
    fi

    # One argument per %s: the old format had 2 conversions for 4 arguments.
    printf "%s%s%s%s\n" "$BOLD" "$RED" "fastfetch is not installed. Please install 'fastfetch' to display the distro logo." "$RESET"
}

# System Overview
system_overview() {
    echo
    echo -e '\033[1;34m============ System Overview =============\033[0m'

    OS="$(. /etc/os-release 2>/dev/null && echo "$PRETTY_NAME")"

    printf "%-12s %s\n" "User:" "$USER@$(hostname)"
    printf "%-12s %s\n" "OS:" "$OS"
    printf "%-12s %s\n" "Kernel:" "$(uname -r)"
    printf "%-12s %s\n" "Uptime:" "$(get_uptime)"
    printf "%-12s %s\n" "Shell:" "bash $BASH_VERSION"
    printf "%-12s %s\n" "CPU Load:" "$(uptime | awk -F'load average:' '{print $2}')"
    printf "%-12s %s\n" "Memory:" "$(free -h | awk '/^Mem:/ {print $3 "/" $2}')"
    printf "%-12s %s\n" "Disk:" "$(df -h / | awk 'NR==2 {print $3 "/" $2 " (" $5 ")"}')"

    GPU="$(get_gpu)"
    [ -n "$GPU" ] && printf "%-12s %s\n" "GPU:" "$GPU"

    echo
}

# Find GPU
get_gpu() {
    if command -v lspci >/dev/null 2>&1; then
        # Prefer NVIDIA / AMD over Intel
        lspci | grep -Ei 'vga|3d|display' | grep -Ei 'nvidia|amd' | head -1 | sed 's/.*: //'
        # Fallback to first GPU if no discrete found
        lspci | grep -Ei 'vga|3d|display' | head -1 | sed 's/.*: //'
    fi
}

# Uptime Calc
get_uptime() {
    local up
    up=$(cut -d. -f1 /proc/uptime)

    local days=$((up / 86400))
    local hours=$(((up % 86400) / 3600))
    local mins=$(((up % 3600) / 60))

    if ((days > 0)); then
        printf "%dd %dh %dm\n" "$days" "$hours" "$mins"
    elif ((hours > 0)); then
        printf "%dh %dm\n" "$hours" "$mins"
    else
        printf "%dm\n" "$mins"
    fi
}

# Display IP
myip() {
    local internal external
    internal=$(ip route get 1.1.1.1 2>/dev/null | grep -oP 'src \K\S+')
    external=$(curl -s --max-time 3 ifconfig.me)

    echo "Internal: ${internal:-unavailable}"
    echo "External: ${external:-unavailable}"
}

##########################################################################################
# Purpose:
#   Collection of interactive shell helper functions for system inspection and
#   package management convenience wrappers. Intended for interactive use
#   (sourced into a shell), not as a standalone executable script.
#
# Globals:
#   PKG_MGR  - exported string set by detect_pkg_mgr to the detected package
#              manager (e.g. apt-get, dnf, zypper, pacman, apk, xbps-install,
#              emerge, nix-env) or "unknown" if none detected.
#
# Functions:
#   command_exists <cmd>
#     - Returns 0 if <cmd> exists in PATH, else non-zero.
#
#   detect_pkg_mgr
#     - Probes common package manager commands in a preferred order and sets
#       PKG_MGR accordingly. Exports PKG_MGR. Returns 0 on success, 1 if none
#       found.
#
#   pkg_init
#     - Calls detect_pkg_mgr (silently when sourced). If a supported manager is
#       detected, it defines manager-specific internal helpers (pkg_install,
#       pkg_search, pkg_update, pkg_upgrade, pkg_remove, pkg_info, pkg_uplist,
#       pkg_autoremove) and user-facing wrappers:
#         install  <pkgs>  -> pkg_install
#         search   <term>  -> pkg_search
#         update            -> pkg_update
#         upgrade           -> pkg_upgrade
#         remove   <pkgs>  -> pkg_remove
#         info     <pkgs>  -> pkg_info   (package details on any manager;
#                                         on pacman, deduped to one block per
#                                         package from the highest-priority repo)
#         uplist            -> pkg_uplist
#         autoremove <args> -> pkg_autoremove
#     - Many implementations invoke sudo and use the distro's recommended flags.
#     - If no supported manager is detected, PKG_MGR="unknown" and the wrappers
#       are not defined.
#
#   install_tools
#     - Installs fzf and ripgrep with the detected package manager if missing.
#
#   psg <process_name>
#     - Prints ps aux header then filters processes (case-insensitive),
#       excluding the grep process. Returns non-zero if usage error.
#
#   sysinfo
#     - Prints concise system information: hostname, kernel, uptime, memory
#       usage, load averages, and root filesystem disk usage. Uses common
#       system utilities (hostname, uname, uptime, free, df).
#
# Notes and caveats:
#   - Functions assume an interactive environment and that external utilities
#     (sudo, tar, apt-get, dnf, pacman, etc.) are available when relevant.
#   - Wrapper semantics vary per package manager (flags, behavior). Read the
#     underlying manager docs if in doubt.
#   - The file auto-calls pkg_init when sourced to populate wrappers if a
#     package manager is detected.
#   - Designed for convenience; audit and adapt commands (especially sudo and
#     autoremove behavior) to your distribution and security policies.
#   - All lines above are comments intended to be included when placing this
#     block into a shell script or README for quick reference.
#########################################################################################
