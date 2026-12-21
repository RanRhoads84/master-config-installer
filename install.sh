#!/usr/bin/env bash

# Simplified installer

IFS=$'\n\t'

# Resolve the repo root once so the installer works from any directory.
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# shellcheck source=libs/text_mods.bash
source "$REPO_ROOT/libs/text_mods.bash"
# shellcheck source=libs/aur_helper.bash
source "$REPO_ROOT/libs/aur_helper.bash"

LOGFILE="$REPO_ROOT/modularconfig-install.log"
DRY_RUN=0
ASSUME_YES=0
SELECT_GROUPS=""
PM_INSTALL_CMD=""
OVERRIDE_PM=""
IGNORE_PKG_DB="${IGNORE_PKG_DB:-0}"
# USE_AUR / AUR_HELPER / AUR_HELPER_OVERRIDE are managed by libs/aur_helper.bash
# PKG_LIST lets tests and power users point at another group list.
CONSOLIDATED_FILE="${PKG_LIST:-$REPO_ROOT/packages/pkg-list.txt}"
declare -a ORDERED_GROUP_INDICES=()

usage() {
    cat <<EOF
Usage: $0 [--dry-run] [--yes] [--log <file>] [--groups <list>]

Options:
  --dry-run        Print commands that would be run (no changes)
  --yes, -y        Assume yes to prompts
  --pm <name>      Override detected package manager (apt|dnf|pacman|zypper)
  --log <file>     Path to log file (default: <repo>/modularconfig-install.log)
  --groups <list>  Comma-separated group names to select non-interactively
  --no-aur         On pacman, do not use an AUR helper (yay/paru)
  -h, --help       Show this help

Environment:
  AUR_HELPER       Force a specific AUR helper binary (e.g., yay, paru)
  USE_AUR          Set to 0 to disable AUR integration (same as --no-aur)

Exit status: 0 ok, 1 bad arguments, 3 package list missing, 4 no install
command, 5 one or more installs failed (see the log).
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
    --dry-run)
        DRY_RUN=1
        shift
        ;;
    --yes | -y | --assume-yes)
        ASSUME_YES=1
        shift
        ;;
    --log) if [ -n "${2:-}" ]; then
        LOGFILE="$2"
        shift 2
    else shift; fi ;;
    --groups) if [ -n "${2:-}" ]; then
        SELECT_GROUPS="$2"
        shift 2
    else shift; fi ;;
    --pm) if [ -n "${2:-}" ]; then
        OVERRIDE_PM="$2"
        shift 2
    else shift; fi ;;
    --no-aur)
        USE_AUR=0
        shift
        ;;
    -h | --help)
        usage
        exit 0
        ;;
    --)
        shift
        break
        ;;
    *) break ;;
    esac
done

if [ -n "$OVERRIDE_PM" ]; then
    case "$OVERRIDE_PM" in
    apt | dnf | pacman | zypper) ;;
    *)
        echo "Error: unsupported package manager '${OVERRIDE_PM}'. Must be one of: apt, dnf, pacman, zypper" >&2
        exit 1
        ;;
    esac
fi

log() {
    local msg="$1"
    printf "%s %s\n" "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$msg" | tee -a "$LOGFILE"
}

# Ctrl+C stops the whole run. Without a trap, yay/pacman die on the signal, the
# loop records that package (and every one after it) as failed, and carries on.
trap 'echo; log "Interrupted (Ctrl+C); stopping"; exit 130' INT

# words <arg>...: join with spaces. IFS is newline here, so a bare "${arr[*]}"
# would put every name on its own log line.
words() {
    local IFS=' '
    printf '%s' "$*"
}

run_cmd() {
    local cmd="$*"
    log "RUN: $cmd"
    if [ "$DRY_RUN" -eq 1 ]; then
        log "DRY-RUN: $cmd"
        return 0
    fi
    bash -c "$cmd"
}

# last_log_error: the newest captured stderr line (see run_logged), for the menu.
last_log_error() {
    grep -E '^[0-9T:Z-]+ +\| ' "$LOGFILE" 2>/dev/null | tail -n 1 | sed -E 's/^[^|]*\| //'
}

# run_logged: like run_cmd for package-manager commands, but stderr is also copied
# into the log (one timestamped line each) so a failure keeps its reason.
# stdout and stdin stay on the terminal for prompts and progress bars.
run_logged() {
    local cmd="$*" rc
    log "RUN: $cmd"
    if [ "$DRY_RUN" -eq 1 ]; then
        log "DRY-RUN: $cmd"
        return 0
    fi
    {
        bash -c "$cmd" 2>&1 1>&3 3>&- | while IFS= read -r _line || [ -n "$_line" ]; do
            printf '%s\n' "$_line" >&2
            printf '%s     | %s\n' "$(date -u +%Y-%m-%dT%H:%M:%SZ)" "$_line" >>"$LOGFILE"
        done
        rc=${PIPESTATUS[0]}
    } 3>&1
    if [ "$rc" -ne 0 ]; then
        log "FAILED (exit $rc): $cmd"
    fi
    return "$rc"
}

safe_run() {
    local cmd="$*"
    log "RUN (safe): $cmd"
    if [ "$DRY_RUN" -eq 1 ]; then
        log "DRY-RUN: $cmd"
        return 0
    fi
    bash -c "$cmd" >>"$LOGFILE" 2>&1 || return 1
}

install_suite_man_page() {
    local man_source="man/man7/modularconfig-suite.7"
    local man_dir="$HOME/.local/share/man/man7"

    if [ ! -f "$man_source" ]; then
        log "Suite manual page not found: $man_source"
        return
    fi

    log "Installing suite manual page"
    run_cmd "mkdir -p \"$man_dir\""
    run_cmd "cp \"$man_source\" \"$man_dir/\""
    if command -v mandb >/dev/null 2>&1; then
        run_cmd "mandb -q \"$HOME/.local/share/man\" >/dev/null 2>&1 || true"
    fi
}

detect_pm() {
    if command -v apt >/dev/null 2>&1; then
        echo apt
        return 0
    fi
    if command -v dnf >/dev/null 2>&1; then
        echo dnf
        return 0
    fi
    if command -v pacman >/dev/null 2>&1; then
        echo pacman
        return 0
    fi
    if command -v zypper >/dev/null 2>&1; then
        echo zypper
        return 0
    fi
    echo unknown
}

set_pm_install_cmd() {
    case "$1" in
    apt) PM_INSTALL_CMD="sudo apt install -y" ;;
    dnf) PM_INSTALL_CMD="sudo dnf install -y" ;;
    # Sync + upgrade happens once per run (see install_package_batch); each group
    # then only installs what is missing.
    pacman) PM_INSTALL_CMD="sudo pacman -S --needed --noconfirm" ;;
    zypper) PM_INSTALL_CMD="sudo zypper install -y" ;;
    *) PM_INSTALL_CMD="sudo apt install -y" ;;
    esac
}

# Leave this commented out for now
#describe_module_scope() {
#  local modules=(browsers git neovim setup system theming modularshell vim-config)
#  local available=()
#  for module in "${modules[@]}"; do
#    if [ -d "$module" ]; then
#      available+=("$module")
#    fi
#  done
#  if [ ${#available[@]} -eq 0 ]; then
#    available=(packages)
#  fi
#  echo "Installer modules: ${available[*]}"
#  log "Installer modules: ${available[*]}"
#}

# shellcheck source=functions/summary.sh
source "$REPO_ROOT/functions/summary.sh"
# shellcheck source=functions/npm.sh
source "$REPO_ROOT/functions/npm.sh"
# shellcheck source=functions/cargo.sh
source "$REPO_ROOT/functions/cargo.sh"
# shellcheck source=functions/vim-config.sh
source "$REPO_ROOT/functions/vim-config.sh"
# shellcheck source=functions/theming.sh
source "$REPO_ROOT/functions/theming.sh"
# shellcheck source=functions/flatpak.sh
source "$REPO_ROOT/functions/flatpak.sh"
# shellcheck source=functions/vscode.sh
source "$REPO_ROOT/functions/vscode.sh"
# shellcheck source=functions/modularshell.sh
source "$REPO_ROOT/functions/modularshell.sh"
# shellcheck source=functions/git-config.sh
source "$REPO_ROOT/functions/git-config.sh"

declare -a MODULE_NAMES=("npm" "Cargo" "Vim Config" "Theming Assets" "Flatpak" "VS Code" "ModularShell" "Git Config")
declare -a MODULE_FUNCS=("do_npm" "do_cargo" "do_vim_config" "do_theming_assets" "do_flatpak_setup" "do_vscode_setup" "do_modularshell" "do_git_config")

# setup_aur_helper <yay|paru>: install the helper, then switch PM_INSTALL_CMD to it.
setup_aur_helper() {
    local helper="$1"
    if install_aur_helper "$helper"; then
        # The helper binary is only on PATH after the build, so detect it again.
        unset AUR_HELPER_OVERRIDE
        if apply_aur_helper "$PM" && [ -n "$AUR_HELPER" ]; then
            log "AUR helper installed: $AUR_HELPER"
            _summary_record "AUR Helper" installed "$AUR_HELPER"
            return 0
        fi
        # Dry-run builds nothing, so there is nothing to detect.
        if [ "$DRY_RUN" -eq 1 ]; then
            _summary_record "AUR Helper" skipped "dry-run"
            return 0
        fi
    fi
    log "AUR helper install failed: $helper"
    _summary_record "AUR Helper" failed "$helper"
    return 1
}

# Front-page menu entry (pacman only).
do_aur_helper() {
    local choice helper
    if [ "$PM" != "pacman" ]; then
        echo "AUR helpers only apply to pacman systems."
        return 0
    fi
    if [ -n "$AUR_HELPER" ]; then
        echo "AUR helper already installed: $AUR_HELPER"
        _summary_record "AUR Helper" already_installed "$AUR_HELPER"
        return 0
    fi
    echo
    echo "  Install an AUR helper (builds from aur.archlinux.org, needs sudo):"
    echo "    1) yay   (recommended)"
    echo "    2) paru"
    echo "    0) cancel"
    printf "  Choice [1]: "
    read -r choice || choice=0
    case "${choice:-1}" in
    1) helper=yay ;;
    2) helper=paru ;;
    *)
        _summary_record "AUR Helper" skipped "cancelled"
        return 0
        ;;
    esac
    setup_aur_helper "$helper" || true
}

if [ -n "$OVERRIDE_PM" ]; then
    PM="$OVERRIDE_PM"
    log "Overriding package manager: $PM"
else
    PM=$(detect_pm)
    if [ "$PM" = "unknown" ]; then
        log "Detected package manager: unknown"
        PM_INSTALL_CMD=""
    else
        log "Detected package manager: $PM"
    fi
fi

if [ -n "$PM" ]; then
    set_pm_install_cmd "$PM"
fi

if apply_aur_helper "$PM"; then
    [ -n "$AUR_HELPER" ] && log "AUR helper detected: $AUR_HELPER"
elif [ "$PM" = "pacman" ] && [ "$USE_AUR" -eq 1 ]; then
    if [ "$(id -u)" -eq 0 ]; then
        log "Running as root: yay/paru refuse to run as root, so only official repo packages will install and AUR packages are skipped. Run as a normal user to use an AUR helper."
    elif [ -n "$AUR_HELPER_OVERRIDE" ]; then
        log "AUR helper override '$AUR_HELPER_OVERRIDE' not found; AUR packages will be skipped"
    else
        log "No AUR helper (yay/paru) found; AUR packages will be skipped. Pick 'AUR Helper' on the first menu page to install one."
    fi
fi

# The front page of the menu offers an AUR helper whenever pacman is the package
# manager (and AUR use is not disabled).
AUR_MENU=0
if [ "$PM" = "pacman" ] && [ "${USE_AUR:-1}" -eq 1 ] && [ "$(id -u)" -ne 0 ]; then
    AUR_MENU=1
fi

if [ ! -f "$CONSOLIDATED_FILE" ]; then
    echo "Package list file not found: $CONSOLIDATED_FILE" >&2
    exit 3
fi

install_suite_man_page

declare -a GROUP_ORDER
declare -a GROUP_VALUES
GROUP_ORDER=()
GROUP_VALUES=()
current_group_index=-1
while IFS= read -r line || [ -n "$line" ]; do
    line_trim=$(echo "$line" | sed -E 's/^\s+|\s+$//g')
    if [ -z "$line_trim" ]; then
        continue
    fi
    if [[ "$line_trim" =~ ^# ]]; then
        header=$(echo "$line_trim" | sed -E 's/^#\s*//')
        if [ -n "$header" ]; then
            current_group_index=${#GROUP_ORDER[@]}
            GROUP_ORDER+=("$header")
            GROUP_VALUES+=("")
        fi
        continue
    fi
    if [ "$current_group_index" -lt 0 ]; then
        continue
    fi
    if [ -z "${GROUP_VALUES[$current_group_index]}" ]; then
        GROUP_VALUES[current_group_index]="$line_trim"
    else
        GROUP_VALUES[current_group_index]+=$'\n'$line_trim
    fi
done <"$CONSOLIDATED_FILE"

# map_name <pkg>: translate a pkg-list name to this distro's package name.
# The list uses one spelling; add a line here when a distro disagrees.
map_name() {
    case "$PM:$1" in
    apt:fd) echo "fd-find" ;;
    apt:go) echo "golang-go" ;;
    dnf:go) echo "golang" ;;
    dnf:fd) echo "fd-find" ;;
    # Debian/Ubuntu: the build libs are only reachable through their -dev
    # packages (the runtime names carry a soname/t64 suffix that changes per
    # release); mysql-server is Ubuntu-only, default-mysql-server exists on both.
    apt:atk) echo "libatk1.0-dev" ;;
    apt:cairo) echo "libcairo2-dev" ;;
    apt:gdk-pixbuf) echo "libgdk-pixbuf-2.0-dev" ;;
    apt:glib2) echo "libglib2.0-dev" ;;
    apt:gtk3) echo "libgtk-3-dev" ;;
    apt:mesa) echo "libgl1-mesa-dev" ;;
    apt:pango) echo "libpango1.0-dev" ;;
    apt:mysql) echo "default-mysql-server" ;;
    apt:ninja) echo "ninja-build" ;;
    apt:netcat) echo "netcat-openbsd" ;;
    apt:nextcloud-client) echo "nextcloud-desktop" ;;
    apt:gnutls) echo "gnutls-bin" ;;
    apt:tldr) echo "tldr-py" ;;
    apt:openssh) echo "openssh-client" ;;
    apt:virt-win-reg) echo "libguestfs-tools" ;;
    # Fedora: redis was replaced by valkey, "gnupg" is gnupg2, npm ships as
    # nodejs-npm, virt-firmware's binary package is the python3 one.
    dnf:gdk-pixbuf) echo "gdk-pixbuf2" ;;
    dnf:mesa) echo "mesa-libGL" ;;
    dnf:redis) echo "valkey" ;;
    dnf:sqlite3) echo "sqlite" ;;
    dnf:ninja) echo "ninja-build" ;;
    dnf:npm) echo "nodejs-npm" ;;
    dnf:gnupg) echo "gnupg2" ;;
    dnf:virt-firmware) echo "python3-virt-firmware" ;;
    pacman:pkg-config) echo "pkgconf" ;;
    pacman:g++) echo "gcc" ;;
    pacman:gpg) echo "gnupg" ;;
    pacman:sqlite3) echo "sqlite" ;;
    # Gone from the Arch repos: atk was folded into at-spi2-core, the old AUR
    # "gdk-pixbuf" is a 0.22 source build that does not compile, mysql became
    # mariadb, redis became valkey, and mongodb in the AUR is a multi-hour Bazel
    # build (the -bin package is the same server, prebuilt).
    pacman:atk) echo "at-spi2-core" ;;
    pacman:gdk-pixbuf) echo "gdk-pixbuf2" ;;
    pacman:mysql) echo "mariadb" ;;
    pacman:redis) echo "valkey" ;;
    pacman:mongodb) echo "mongodb-bin" ;;
    pacman:wireshark) echo "wireshark-qt" ;;
    pacman:netcat) echo "openbsd-netcat" ;;
    pacman:libreoffice) echo "libreoffice-fresh" ;;
    *) echo "$1" ;;
    esac
}

is_installed() {
    local pkg="$1"
    if [ "${IGNORE_PKG_DB:-0}" -eq 1 ]; then
        return 1
    fi
    case "$PM" in
    apt) dpkg -s "$pkg" >/dev/null 2>&1 && return 0 || true ;;
    pacman) pacman -Qi "$pkg" >/dev/null 2>&1 && return 0 || true ;;
    dnf | zypper) rpm -q "$pkg" >/dev/null 2>&1 && return 0 || true ;;
    esac
    if command -v "$pkg" >/dev/null 2>&1; then
        return 0
    fi
    return 1
}

declare -a SUBMENU_SELECTIONS=()
declare -a GROUP_INSTALLED=()
declare -a GROUP_TOTAL=()
ORDERED_GROUP_INDICES=()
for i in "${!GROUP_ORDER[@]}"; do
    ORDERED_GROUP_INDICES+=("$i")
done

get_group_packages() {
    local group_idx="$1"
    local pkg
    local packages=()
    while IFS= read -r pkg; do
        pkg=$(echo "$pkg" | sed -E 's/^\s+|\s+$//g')
        [ -z "$pkg" ] && continue
        packages+=("$pkg")
    done <<<"${GROUP_VALUES[$group_idx]}"
    printf '%s\n' "${packages[@]}"
}

APT_UPDATED=0
PACMAN_SYNCED=0
install_package_batch() {
    local packages=("$@")
    local mapped=()
    local pkg
    # bat-extras rides along with bat: the shell config runs batman at startup.
    local has_bat=0 has_extras=0
    for pkg in "${packages[@]}"; do
        [ "$pkg" = "bat" ] && has_bat=1
        [ "$pkg" = "bat-extras" ] && has_extras=1
    done
    if [ "$has_bat" -eq 1 ] && [ "$has_extras" -eq 0 ]; then
        packages+=("bat-extras")
    fi
    for pkg in "${packages[@]}"; do
        [ -z "$pkg" ] && continue
        mapped+=("$(map_name "$pkg")")
    done
    local to_install=()
    for pkg in "${mapped[@]}"; do
        if is_installed "$pkg"; then
            log "Skipping installed package: $pkg"
            ((_PKG_ALREADY_INSTALLED++)) || true
        else
            to_install+=("$pkg")
        fi
    done
    if [ ${#to_install[@]} -eq 0 ]; then
        log "All selected packages appear to be installed. Nothing to do."
        return 0
    fi
    if [ "$PM" = "apt" ] && [ "$APT_UPDATED" -eq 0 ]; then
        run_cmd "sudo apt update"
        APT_UPDATED=1
    fi
    if [ "$PM" = "pacman" ] && [ "$PACMAN_SYNCED" -eq 0 ]; then
        # One refresh + upgrade per run. Installing with a stale database fails, and
        # refreshing without upgrading risks a partial upgrade.
        run_logged "sudo pacman -Syu --noconfirm" || log "pacman sync/upgrade failed; continuing"
        PACMAN_SYNCED=1
    fi
    if [ -z "$PM_INSTALL_CMD" ]; then
        echo "No installation command configured for $PM" >&2
        exit 4
    fi
    # Check repository availability per-package, install what's available and
    # report packages that are not found in the configured repositories.
    pkg_available() {
        local p="$1"
        if [ "${IGNORE_PKG_DB:-0}" -eq 1 ]; then
            return 0
        fi
        case "$PM" in
        apt)
            # An unknown name prints nothing and still exits 0, so require a real
            # "Candidate:" version rather than only ruling out "(none)".
            local cand
            cand=$(apt-cache policy "$p" 2>/dev/null | awk '/^ *Candidate:/ {print $2; exit}')
            [ -n "$cand" ] && [ "$cand" != "(none)" ]
            ;;
        dnf)
            dnf --quiet list available "$p" >/dev/null 2>&1 && return 0 || return 1
            ;;
        pacman)
            if pacman -Si "$p" >/dev/null 2>&1; then
                return 0
            fi
            if [ -n "$AUR_HELPER" ]; then
                "$AUR_HELPER" -Si "$p" >/dev/null 2>&1 && return 0 || return 1
            fi
            return 1
            ;;
        zypper)
            zypper se -s "$p" >/dev/null 2>&1 && return 0 || return 1
            ;;
        *)
            return 1
            ;;
        esac
    }

    local avail=()
    local missing=()
    for pkg in "${to_install[@]}"; do
        if pkg_available "$pkg"; then
            avail+=("$pkg")
        else
            missing+=("$pkg")
            ((_PKG_UNAVAILABLE++)) || true
            _PKG_UNAVAILABLE_NAMES+=("$pkg")
        fi
    done

    if [ ${#avail[@]} -eq 0 ]; then
        log "No available packages found in repositories for: $(words "${missing[@]}")"
        if [ ${#missing[@]} -gt 0 ]; then
            log "Skipping ${#missing[@]} missing packages"
        fi
        return 0
    fi

    log "Installing ${#avail[@]} packages for $PM"
    local pkg_list
    pkg_list=$(printf '%s ' "${avail[@]}")
    if run_logged "$PM_INSTALL_CMD $pkg_list"; then
        ((_PKG_INSTALLED += ${#avail[@]})) || true
    elif [ ${#avail[@]} -eq 1 ]; then
        log "Failed to install: ${avail[0]}"
        ((_PKG_FAILED++)) || true
        _PKG_FAILED_NAMES+=("${avail[0]}")
        _PKG_FAILED_WHY+=("$(last_log_error)")
    else
        # apt, pacman and dnf abort the whole transaction over one bad package, so
        # retry one at a time: the rest still install and the culprit is named.
        log "Batch install failed; retrying packages one at a time"
        for pkg in "${avail[@]}"; do
            if run_logged "$PM_INSTALL_CMD $pkg"; then
                ((_PKG_INSTALLED++)) || true
            else
                log "Failed to install: $pkg"
                ((_PKG_FAILED++)) || true
                _PKG_FAILED_NAMES+=("$pkg")
                _PKG_FAILED_WHY+=("$(last_log_error)")
            fi
        done
    fi
    if [ ${#missing[@]} -gt 0 ]; then
        log "Packages not found in repos and skipped: $(words "${missing[@]}")"
    fi
}

show_package_submenu() {
    local group_idx="$1"
    local group_name="${GROUP_ORDER[$group_idx]}"
    local group_data="${GROUP_VALUES[$group_idx]}"

    clear
    echo -e "  ${BOLD}${BRIGHT_CYAN}=== ${group_name} ===${NC}"
    echo -e "  ${DIM}Select packages to install (numbers, ranges, or 'all'):${NC}"
    echo

    local pkg_options=()
    local pkg_status=()
    local pkg_names=()
    local pkg
    while IFS= read -r pkg; do
        pkg=$(echo "$pkg" | sed -E 's/^\s+|\s+$//g')
        [ -z "$pkg" ] && continue
        pkg_names+=("$pkg")
        local mapped
        mapped=$(map_name "$pkg")
        if is_installed "$mapped"; then
            pkg_options+=("$pkg [INSTALLED]")
            pkg_status+=("installed")
        else
            pkg_options+=("$pkg [TO INSTALL]")
            pkg_status+=("to_install")
        fi
    done <<<"$group_data"

    if [ "${#pkg_names[@]}" -eq 0 ]; then
        echo "No packages defined for this group."
        return 0
    fi

    local install_all_choice=$((${#pkg_options[@]} + 1))

    for i in "${!pkg_options[@]}"; do
        if [ "${pkg_status[$i]}" = "installed" ]; then
            printf "  ${GREEN}%3d)${NC} %s\n" "$((i + 1))" "${pkg_options[$i]}"
        else
            printf "  ${YELLOW}%3d)${NC} %s\n" "$((i + 1))" "${pkg_options[$i]}"
        fi
    done
    printf "  ${CYAN}%3d)${NC} Install ALL packages in this group\n" "$install_all_choice"
    echo -e "  ${DIM}    0) Back${NC}"
    echo

    local selected_packages=()
    local choice
    local invalid=0
    while true; do
        selected_packages=()
        printf "  ${BOLD}Choice (0-%d, 'all', 'back'):${NC} " "$install_all_choice"
        if ! read -r choice; then
            echo
            echo "Input stream ended while selecting packages. Returning to main menu..."
            return 0
        fi
        local choice_trim
        choice_trim="$(echo "$choice" | tr -d '[:space:]')"
        case "${choice_trim,,}" in
        b | back)
            echo "Returning to main menu..."
            return 0
            ;;
        a | all)
            for pending in "${!pkg_status[@]}"; do
                if [ "${pkg_status[$pending]}" = "to_install" ]; then
                    selected_packages+=("${pkg_names[$pending]}")
                fi
            done
            if [ ${#selected_packages[@]} -gt 0 ]; then
                echo "Selected all packages that need installation (${#selected_packages[@]} packages)"
            else
                echo "No pending packages in this group."
            fi
            break
            ;;
        esac
        if [[ -z "$choice" ]]; then
            for idx in "${!pkg_status[@]}"; do
                if [ "${pkg_status[$idx]}" = "to_install" ]; then
                    selected_packages+=("${pkg_names[$idx]}")
                fi
            done
            if [ ${#selected_packages[@]} -gt 0 ]; then
                echo "Selected all packages that need installation (${#selected_packages[@]} packages)"
            else
                echo "No pending packages in this group."
            fi
            break
        fi

        IFS=',' read -r -a picks <<<"$choice"
        invalid=0
        local -A seen=()
        for pick in "${picks[@]}"; do
            pick=$(echo "$pick" | sed -E 's/^\s+|\s+$//g')
            [ -z "$pick" ] && continue
            if [[ ! "$pick" =~ ^[0-9]+$ ]]; then
                invalid=1
                break
            fi
            if [ "$pick" -eq 0 ]; then
                echo "Returning to main menu..."
                return 0
            fi
            if [ "$pick" -gt "$install_all_choice" ]; then
                invalid=1
                break
            fi
            if [ "$pick" -eq "$install_all_choice" ]; then
                selected_packages=()
                for pending in "${!pkg_status[@]}"; do
                    if [ "${pkg_status[$pending]}" = "to_install" ]; then
                        selected_packages+=("${pkg_names[$pending]}")
                    fi
                done
                echo "Selected all packages that need installation (${#selected_packages[@]} packages)"
                break 2
            fi
            idx=$((pick - 1))
            if [ "$idx" -lt 0 ] || [ "$idx" -ge "${#pkg_options[@]}" ]; then
                invalid=1
                break
            fi
            if [ "${pkg_status[$idx]}" = "installed" ]; then
                echo "Package '${pkg_names[$idx]}' is already installed. Skipping."
            else
                if [[ -z "${seen[$idx]+x}" ]]; then
                    seen["$idx"]=1
                    selected_packages+=("${pkg_names[$idx]}")
                    echo "Selected: ${pkg_names[$idx]}"
                fi
            fi
        done
        if [ "$invalid" -eq 1 ]; then
            echo "Invalid choice: $choice"
            continue
        fi
        if [ "${#selected_packages[@]}" -gt 0 ]; then
            echo "Selected ${#selected_packages[@]} package(s) from ${group_name}"
        fi
        break
    done

    SUBMENU_SELECTIONS=("${selected_packages[@]}")
}

_build_group_counts() {
    local i pkg mapped total installed
    for i in "${!GROUP_ORDER[@]}"; do
        total=0
        installed=0
        if [ -n "${GROUP_VALUES[$i]}" ]; then
            while IFS= read -r pkg; do
                pkg=$(echo "$pkg" | sed -E 's/^\s+|\s+$//g')
                [ -z "$pkg" ] && continue
                ((total++))
                mapped=$(map_name "$pkg")
                is_installed "$mapped" && ((installed++)) || true
            done <<<"${GROUP_VALUES[$i]}"
        fi
        GROUP_INSTALLED[i]=$installed
        GROUP_TOTAL[i]=$total
    done
}

_refresh_group_count() {
    local i="$1" pkg mapped total=0 installed=0
    if [ -n "${GROUP_VALUES[$i]}" ]; then
        while IFS= read -r pkg; do
            pkg=$(echo "$pkg" | sed -E 's/^\s+|\s+$//g')
            [ -z "$pkg" ] && continue
            ((total++))
            mapped=$(map_name "$pkg")
            is_installed "$mapped" && ((installed++)) || true
        done <<<"${GROUP_VALUES[$i]}"
    fi
    GROUP_INSTALLED[i]=$installed
    GROUP_TOTAL[i]=$total
}

process_group_selection() {
    local group_idx="$1"
    show_package_submenu "$group_idx"
    if [ ${#SUBMENU_SELECTIONS[@]} -eq 0 ]; then
        return 0
    fi
    install_package_batch "${SUBMENU_SELECTIONS[@]}"
    _refresh_group_count "$group_idx"
    SUBMENU_SELECTIONS=()
}

# menu_report <failed> <unavailable> <failed names> <summary items>: counts from
# before a menu action. If the action failed or skipped anything, say so and wait;
# otherwise the menu's next redraw would clear the message before it is read.
# menu_module_row <number> <name>: a menu row for a setup module (no counts).
# The "─" placeholders sit in the format string, not in a %9s/%13s argument:
# printf pads by bytes, and a 3-byte "─" left those cells two columns short.
menu_module_row() {
    printf "  ${DIM}${CYAN}│${NC} %2d ${DIM}${CYAN}│${NC} %-28s ${DIM}${CYAN}│${NC} ${DIM}%8s─${NC} ${DIM}${CYAN}│${NC} ${DIM}%12s─${NC} ${DIM}${CYAN}│${NC}\n" \
        "$1" "$2" "" ""
}

menu_report() {
    local f_before="$1" u_before="$2" n_before="$3" i_before="$4"
    local f_now u_now i item label status detail
    f_now=$(install_failure_count)
    u_now=$_PKG_UNAVAILABLE
    ((f_now > f_before || u_now > u_before)) || return 0
    echo
    if ((f_now > f_before)); then
        echo -e "  ${BOLD}${BRIGHT_RED}✘ $((f_now - f_before)) failed${NC}"
        for ((i = n_before; i < ${#_PKG_FAILED_NAMES[@]}; i++)); do
            echo -e "    ${RED}✘${NC} ${_PKG_FAILED_NAMES[$i]}${_PKG_FAILED_WHY[$i]:+  ${DIM}${_PKG_FAILED_WHY[$i]}${NC}}"
        done
        for ((i = i_before; i < ${#_SUMMARY_ITEMS[@]}; i++)); do
            IFS='|' read -r label status detail <<<"${_SUMMARY_ITEMS[$i]}"
            [ "$status" = "failed" ] && echo -e "    ${RED}✘${NC} $label${detail:+  ${DIM}($detail)${NC}}"
        done
        echo -e "  ${DIM}Reason and full output: $LOGFILE (lines marked |)${NC}"
    fi
    if ((u_now > u_before)); then
        echo -e "  ${YELLOW}$((u_now - u_before)) not available in the repos (skipped):${NC}"
        for ((i = u_before; i < ${#_PKG_UNAVAILABLE_NAMES[@]}; i++)); do
            echo -e "    ${DIM}—${NC} ${_PKG_UNAVAILABLE_NAMES[$i]}"
        done
    fi
    echo
    printf "  Press Enter to return to the menu... "
    read -r _ || true
}

if [ -n "$AUR_HELPER" ]; then
    echo "Package manager: $PM (with AUR via $AUR_HELPER)"
else
    echo "Package manager: $PM"
fi

# --groups wins over --yes: --yes alone means "all groups", not "ignore --groups".
if [ "$ASSUME_YES" -eq 1 ] && [ -z "$SELECT_GROUPS" ]; then
    for i in "${!GROUP_ORDER[@]}"; do
        mapfile -t group_pkgs < <(get_group_packages "$i")
        install_package_batch "${group_pkgs[@]}"
    done
elif [ -n "$SELECT_GROUPS" ]; then
    declare -a SELECTED_GROUP_INDICES=()
    IFS=',' read -r -a requested <<<"$SELECT_GROUPS"
    for requested_name in "${requested[@]}"; do
        name_trim=$(echo "$requested_name" | sed -E 's/^\s+|\s+$//g')
        for i in "${!GROUP_ORDER[@]}"; do
            if [ "${GROUP_ORDER[$i]}" = "$name_trim" ]; then
                SELECTED_GROUP_INDICES+=("$i")
                break
            fi
        done
    done
    if [ ${#SELECTED_GROUP_INDICES[@]} -eq 0 ]; then
        echo "No matching groups for --groups: $SELECT_GROUPS" >&2
        exit 1
    fi
    for idx in "${SELECTED_GROUP_INDICES[@]}"; do
        mapfile -t group_pkgs < <(get_group_packages "$idx")
        install_package_batch "${group_pkgs[@]}"
    done
else
    _build_group_counts
    while true; do
        clear
        TOP_MODULES=()
        if [ -n "$AUR_HELPER" ]; then
            echo -e "${BOLD}${BRIGHT_CYAN}  ModularConfig Suite Installer${NC}  ${DIM}[${PM} + ${AUR_HELPER}]${NC}"
        else
            echo -e "${BOLD}${BRIGHT_CYAN}  ModularConfig Suite Installer${NC}  ${DIM}[${PM}]${NC}"
        fi
        echo
        echo -e "  ${DIM}${CYAN}┌────┬──────────────────────────────┬───────────┬───────────────┐${NC}"
        printf "  ${DIM}${CYAN}│${NC} ${BOLD}%-2s${NC} ${DIM}${CYAN}│${NC} ${BOLD}%-28s${NC} ${DIM}${CYAN}│${NC} ${BOLD}%-9s${NC} ${DIM}${CYAN}│${NC} ${BOLD}%-13s${NC} ${DIM}${CYAN}│${NC}\n" \
            "ID" "Group" "Installed" "Not Installed"
        echo -e "  ${DIM}${CYAN}├────┼──────────────────────────────┼───────────┼───────────────┤${NC}"

        actions=()
        # Front page order: ModularShell, Vim Config, the AUR helper, then the groups.
        # The other modules stay under Setup & Configuration.
        for _top in "ModularShell" "Vim Config"; do
            for mi in "${!MODULE_NAMES[@]}"; do
                [ "${MODULE_NAMES[$mi]}" = "$_top" ] && TOP_MODULES+=("$mi")
            done
        done
        for mi in "${TOP_MODULES[@]}"; do
            actions+=("module:$mi")
            menu_module_row "${#actions[@]}" "${MODULE_NAMES[$mi]}"
        done
        if [ "$AUR_MENU" -eq 1 ]; then
            actions+=("aur")
            if [ -n "$AUR_HELPER" ]; then
                aur_have="$AUR_HELPER"
                aur_str="  done"
                aur_color="${GREEN}"
            else
                aur_have="-"
                aur_str="install"
                aur_color="${YELLOW}"
            fi
            printf "  ${DIM}${CYAN}│${NC} %2d ${DIM}${CYAN}│${NC} %-28s ${DIM}${CYAN}│${NC} ${GREEN}%9s${NC} ${DIM}${CYAN}│${NC} ${aur_color}%13s${NC} ${DIM}${CYAN}│${NC}\n" \
                "${#actions[@]}" "AUR Helper (yay/paru)" "$aur_have" "$aur_str"
        fi
        for idx in "${ORDERED_GROUP_INDICES[@]}"; do
            g="${GROUP_ORDER[$idx]}"
            installed=${GROUP_INSTALLED[$idx]:-0}
            total=${GROUP_TOTAL[$idx]:-0}
            pending=$((total - installed))

            if ((total == 0)); then
                pending_str="  -"
                pending_color="${DIM}"
            elif ((pending == 0)); then
                pending_str="  done"
                pending_color="${GREEN}"
            else
                pending_str="$pending"
                pending_color="${YELLOW}"
            fi

            actions+=("group:$idx")
            num=${#actions[@]}
            printf "  ${DIM}${CYAN}│${NC} %2d ${DIM}${CYAN}│${NC} %-28s ${DIM}${CYAN}│${NC} ${GREEN}%9d${NC} ${DIM}${CYAN}│${NC} ${pending_color}%13s${NC} ${DIM}${CYAN}│${NC}\n" \
                "$num" "$g" "$installed" "$pending_str"
        done

        echo -e "  ${DIM}${CYAN}├────┴──────────────────────────────┴───────────┴───────────────┤${NC}"
        printf "  ${DIM}${CYAN}│${NC} ${DIM}%-62s${NC}${DIM}${CYAN}│${NC}\n" "  Setup & Configuration"
        echo -e "  ${DIM}${CYAN}├────┬──────────────────────────────┬───────────┬───────────────┤${NC}"

        for mi in "${!MODULE_NAMES[@]}"; do
            [[ " $(words "${TOP_MODULES[@]}") " == *" $mi "* ]] && continue
            actions+=("module:$mi")
            menu_module_row "${#actions[@]}" "${MODULE_NAMES[$mi]}"
        done

        all_idx=$((${#actions[@]} + 1))
        actions+=("all")

        echo -e "  ${DIM}${CYAN}├────┴──────────────────────────────┴───────────┴───────────────┤${NC}"
        printf "  ${DIM}${CYAN}│${NC}  %-2s  %-57s${DIM}${CYAN}│${NC}\n" "0" "Exit installer"
        printf "  ${DIM}${CYAN}│${NC} %-3s  %-57s${DIM}${CYAN}│${NC}\n" "$all_idx" "Install all groups and run setup"
        echo -e "  ${DIM}${CYAN}└───────────────────────────────────────────────────────────────┘${NC}"
        echo
        printf "  ${BOLD}Choice [0-%-s]:${NC} " "$all_idx"

        if ! read -r main_choice; then
            echo
            log "Input stream ended; exiting menu."
            break
        fi
        main_choice_trim="$(echo "$main_choice" | tr -d '[:space:]')"
        if [[ -z "$main_choice_trim" ]]; then
            continue
        fi
        case "${main_choice_trim,,}" in
        q | quit | exit)
            echo "Exiting installer..."
            break
            ;;
        esac
        if [[ ! "$main_choice_trim" =~ ^[0-9]+$ ]]; then
            echo -e "  ${RED}Invalid input: $main_choice${NC}"
            sleep 1
            continue
        fi
        if [ "$main_choice_trim" -eq 0 ]; then
            echo "Exiting installer..."
            break
        fi
        sel_index=$((main_choice_trim - 1))
        if [ "$sel_index" -lt 0 ] || [ "$sel_index" -ge "${#actions[@]}" ]; then
            echo -e "  ${RED}Choice out of range: $main_choice${NC}"
            sleep 1
            continue
        fi
        action="${actions[$sel_index]}"
        _mr_f=$(install_failure_count)
        _mr_u=$_PKG_UNAVAILABLE
        _mr_n=${#_PKG_FAILED_NAMES[@]}
        _mr_i=${#_SUMMARY_ITEMS[@]}
        case "$action" in
        aur)
            do_aur_helper
            ;;
        group:*)
            process_group_selection "${action#group:}"
            ;;
        module:*)
            mi="${action#module:}"
            "${MODULE_FUNCS[$mi]}"
            ;;
        all)
            # The helper goes first so AUR-only packages in later groups can install.
            [ "$AUR_MENU" -eq 1 ] && do_aur_helper
            for j in "${!GROUP_ORDER[@]}"; do
                mapfile -t _all_pkgs < <(get_group_packages "$j")
                install_package_batch "${_all_pkgs[@]}"
                _refresh_group_count "$j"
            done
            for mi in "${!MODULE_FUNCS[@]}"; do
                "${MODULE_FUNCS[$mi]}"
            done
            break
            ;;
        esac
        menu_report "$_mr_f" "$_mr_u" "$_mr_n" "$_mr_i"
    done
fi

log "Install step completed (dry-run=$DRY_RUN)"

print_install_summary

# Exit 5 when anything failed so scripts and CI notice; the log has the reasons.
if [ "$(install_failure_count)" -gt 0 ]; then
    exit 5
fi
