# ModularConfig Suite - Development Log

## Project Overview
Unified Linux package installer supporting multiple distributions (apt, dnf, pacman, zypper) with intelligent package management and user-friendly interface.

## Completed Features ✅

### Core Functionality
- **Package Manager Detection**: Automatic detection of apt, dnf, pacman, zypper
- **Package Mapping**: Handles distribution-specific package naming (e.g., fd-find vs fd)
- **Installation Commands**: Proper command generation for each package manager
- **Dry Run Mode**: Preview installations without making changes
- **Logging**: Comprehensive installation logging to modularconfig-install.log

### Package Organization  
- **Consolidated Package List**: Single file (packages/pkg-list.txt) with categorized groups
- **Alphabetized Categories**: Groups sorted alphabetically by header
- **Alphabetized Packages**: All packages within each group sorted alphabetically
- **Installation Status**: Shows "X installed, Y to install" for each group

### User Interface Enhancements
- **Main Menu**: Clear display of all package groups with status indicators
- **Submenu System**: Individual package selection within each group
- **Comma-Separated Input**: Enter multiple package choices like "1,3,5"
- **Smart Selection**: Press Enter to install all packages needing installation
- **Navigation**: "Back to main menu" option in submenus

### Additional Features
- **NPM Package Support**: Installs global npm packages
- **Cargo Package Support**: Installs Rust packages via cargo
- **Vim Configuration**: Automated vim setup installation
- **Non-Interactive Mode**: --groups flag for automated installation
- **Command Line Options**: --dry-run, --yes, --log, --groups
- **ModularNotes Rebrand**: Replaced ButterScripts naming with ModularNotes/ModularShell across installers, CLI helpers, and configs (now sourcing ~/.config/modularnotes/modularnotes.conf).

### Documentation & Man Pages
- **Suite Man Page**: `install.sh` installs the CSI manual page (`man modularconfig-suite`) into `~/.local/share/man/man7`.
- **ModularShell Man Page**: `modularshell/install.sh` installs the ModularShell manual page (`man modularshell`).
- **README Refresh**: Updated to match current module layout, package list path, and testing guidance.

## Current Issues 🚨

No active issues. Submenu package selection now installs the chosen packages as expected.
Full end-to-end install was attempted in a sandboxed run and hit sudo/permission/network restrictions.

### Files Updated (Recent)
- `install.sh`: Suite man page install step
- `man/man7/modularconfig-suite.7`: CSI manual page
- `modularshell/install.sh`: ModularShell man page install step
- `modularshell/man/man7/modularshell.7`: ModularShell manual page
- `README.md`: Aligned overview with current layout and package list path
- `AGENTS.md`: Updated AI instructions to match current layout and examples
- `AGENTS_GUIDE.md`: Updated scope and package list references
- `INSTALLER.md`: Updated optional flows and package list notes
- `theming/install_fonts-wallpapers.sh`: Wired into `install.sh` optional installer flow
- `install.sh`: Improved submenu input handling and added main-menu quit alias
- `modularshell/install.sh`: Copies `libs/` into `~/.config/bash/libs`
- `modularshell/bash/prompt.bash`: Falls back to repo `libs/` when needed
- `libs/menu.bash`: Sources `text_mods.bash` via `script_dir`
- `demo_menu.sh`: Uses `libs/` paths for demo menu helpers
- `setup/optional_tools.sh`: Uses `script_dir` to source `libs/`
- `vim-config/depends.sh`: Uses `script_dir` to source `libs/`
- `vim-config/install.sh`: Uses `script_dir` to source `libs/` and handles `.vim/vimrc` installs with a `~/.vimrc` shim
- `vim-config/.vim/vimrc`: Moved the main vimrc into the `.vim` directory
- `install.sh`: Updated menu prompts to mention `all/back` and `q/quit/exit`
- `packages/pkg-list.txt`: Sorted packages within groups
- `install.sh`: Fixed VS Code repo file creation for dnf/zypper/apt
- `packages/npm.txt`: Optional npm package template list
- `packages/cargo.txt`: Optional cargo package template list
- `modularshell/README.md`: Removed legacy ButterBash content, added man page note
- `modularshell/DOCUMENTATION.md`: Modernized naming and repo references
- `modularnotes/README.md`: Updated optional tools description
- `modularnotes/HOW-TO.md`: Removed legacy ButterNotes section

## Next Steps 📋

### Immediate (High Priority)
1. **Validate man page installs**: Confirm `man modularconfig-suite` and `man modularshell` resolve after running installers.
2. **Test full installation flow**: Ensure end-to-end functionality works after any installer wiring changes.

### Medium Priority  
No medium-priority items currently queued.

### Future Enhancements
1. **Dependency resolution**: Handle package dependencies automatically.
2. **Rollback functionality**: Ability to undo installations.
3. **Configuration profiles**: Save/load different package selection profiles.
4. **Progress reporting**: Summarize per-group install results and timing.

## Technical Notes

### Architecture
- Bash script with modular function design
- Global state management via arrays (GROUP_ORDER, GROUP_VALUES, SUBMENU_SELECTIONS)
- Package manager abstraction layer
- Interactive menu system using bash select/read

### Key Functions
- `detect_pm()`: Package manager detection
- `is_installed()`: Check package installation status  
- `map_name()`: Handle package name differences
- `show_package_submenu()`: Individual package selection interface

### Data Structures
- `GROUP_ORDER[]`: Array of category names (alphabetized)
- `GROUP_VALUES[]`: Array of package lists per category
- `SUBMENU_SELECTIONS[]`: Selected packages from the active submenu

## Testing Status
- ✅ Main menu displays correctly
- ✅ Package status detection works
- ✅ Submenu interface renders properly
- ✅ Submenu package selection works (FIXED)
- ✅ Non-interactive modes work (--dry-run, --yes, --groups)
- ✅ Package manager detection reliable
- ✅ Dry-run matrix rerun clean after removing stale `describe_module_scope` call.
- ✅ Dry-run matrix clean after wiring theming assets into `install.sh`.
- ✅ Dry-run matrix clean after menu/lib updates (`tests/scripts/test_dry_all_pm.sh`).
- ✅ Dry-run matrix clean after package list and menu prompt updates.
- ⚠ End-to-end install attempted in sandbox: sudo blocked (`no new privileges`), user-home writes denied for man pages/vim/wallpapers, and network failures for font downloads/Flatpak; needs a real host run.

---
*Last Updated: December 28, 2025*
*Current Focus: Full install validation + man page verification*

## Recent Changes (December 28, 2025)
- **Reusable Menu Helper**: Added/updated `libs/menu.bash` to support caller-populated menus (items/meta arrays) and return selected indices to the calling script.
- **Packaged Lib Sourcing**: Updated demo script approach to source libraries via `script_dir/libs/...` so scripts work when packaged and run from any working directory.
- **Theming Assets**: Wired `theming/install_fonts-wallpapers.sh` into the main installer prompt flow.
- **Manual Pages**: Added CSI and ModularShell man pages and wired installers to install them.
- **README Alignment**: Refreshed the top-level README to match current modules and installer behavior.
- **Agent Guidance**: Updated `AGENTS.md` to track current paths, examples, and man page locations.
- **Dry-run Fix**: Removed a stale `describe_module_scope` call in `install.sh` that caused dry-run failures.
- **Dry-run Validation**: Re-ran `tests/scripts/test_dry_all_pm.sh` and confirmed clean logs.
- **Input Validation**: Improved submenu parsing to handle whitespace, duplicates, and common aliases.
- **Lib Path Cleanup**: Standardized helper sourcing on `script_dir` and `libs/`.
- **Optional Lists**: Added `packages/npm.txt` and `packages/cargo.txt` templates.
- **Menu Exit Alias**: Added main menu `q/quit/exit` handling.
- **Lib Install Copy**: ModularShell installer now copies `libs/` into `~/.config/bash/libs`.
- **Dry-run Validation**: Re-ran the dry-run matrix after menu/lib updates.
- **Menu Prompt Hints**: Documented `all/back` and quit aliases in menu prompts.
- **Package List Cleanup**: Sorted `packages/pkg-list.txt` entries within groups.
- **Installer Doc Refresh**: Updated `INSTALLER.md` to match current flows and optional npm/cargo lists.
- **Dry-run Validation**: Re-ran the dry-run matrix after menu/prompt and package list updates.
- **Doc Cleanup**: Trimmed legacy ButterNotes content and updated module READMEs to match current CSI layout.
- **VS Code Repo Fix**: Switched repo file creation to `printf | tee` to avoid heredoc indentation issues.
- **Vim Config Layout**: Moved vimrc under `.vim/vimrc` and updated the installer to create a `~/.vimrc` shim when needed.
- **Fastfetch Removal**: Removed fastfetch from optional installer flows while keeping it in the package list.
- **Full Install Attempt**: Ran `./install.sh --yes` in sandbox and captured sudo/permission/network blockers for follow-up on a real host.

## Vim Config Rewrite (December 18, 2025 -> branch `vim-dev`)
- **XDG Layout**: `vim-config/install.sh` copies the repo copy `vim-config/vim/` to `~/.config/vim` (no clone, no network for the config). An existing git checkout is left alone; a plain directory is moved to `.bak.<timestamp>`.
- **Dependencies**: `vim-config/depends.sh` now installs node/npm, go and make for coc.nvim, coc-cspell-lite, copilot.vim and vim-hexokinase, in one transaction per package manager (no `pacman -Syu`).
- **Plugin Bootstrap**: Headless `vim -es -N -u <vimrc>` clones plugins and runs npm builds. `-N` is required because `-u <file>` leaves Vim compatible and breaks `\` line continuations.
- **Portable coc-settings**: Dropped hardcoded nvm cspell dictionary paths; coc-cspell-lite bundles those dictionaries.
- **Docs**: Added `vim-config/README.md` and removed the stale `readme.org`.
- **Dropped**: nvim support. Plugin updates stay with the weekly loader in `plugins.vim`.
- **Package List**: Added a `Programming Languages` group (go, nodejs, npm) with `go` mapped to `golang-go` on apt and `golang` on dnf.
- **--groups Fix**: `--yes` took precedence over `--groups`, so `--yes --groups X` installed every group. `--groups` now wins; `--yes` alone still means all groups. Covered by `tests/bats/test_groups.bats`.
- **Standalone Deps**: `vim-config/install.sh` now runs `depends.sh` itself (skip with `--no-deps`), so the module works outside the main installer. `functions/vim-config.sh` calls only `install.sh`.
- **Tests**: Added `tests/bats/test_vim_config.bats` (17 tests, fake `$HOME` and stubbed PATH, no network or sudo). Dry-run matrix re-run clean on apt, dnf, pacman and zypper; it does not exercise the Vim step, which the bats tests cover instead.


## ModularShell Update (December 18, 2026 -> branch `modularshell-dev`)
- **Config Import**: Pulled the current `~/.config/bash` files into the repo (`.bashrc`, aliases, bat, prompt, system, new `functions/user.bash`). Secrets and the wake-on-LAN host table stay out: `bashrc.local.example` is a sanitized template, and `wake` reads its `users` array from `~/.bashrc.local`.
- **One .bashrc**: `bashrc.example` is the single shipped `.bashrc`; the duplicate `modularshell/.bashrc` is gone.
- **Colors**: `libs/text_mods.bash` is now a compatibility layer over `mod_setaf.bash` and `color_setaf.bash` (tput, all 256 colors), keeping every old variable name. Safe under `set -e` with `NO_COLOR`, no `TERM` or no `tput`; a tput shadow makes it ~0.16s instead of ~0.35s.
- **One Installer**: `modularshell/install.sh` is the only implementation (`--yes`, `--no-confirm`, `--dry-run`); `functions/modularshell.sh` only wraps it. The old wrapper's 3-argument `cp` always failed.
- **Non-destructive**: the old `~/.config/bash` and `~/.bashrc` are moved into one `~/.config/bash.backup.<ts>/` (`.bashrc.home`), never deleted; `~/.bashrc.local` is never touched. Sources are checked before anything moves.
- **Installer fixes**: the optional prompts crashed under `set -e` when `/dev/tty` existed but was unopenable; `brew` was mapped to zypper.
- **Idempotent reloads**: `path_prepend`/`path_append` and a guarded history hook, so `source ~/.bashrc` no longer stacks `PATH` entries or `PROMPT_COMMAND`.
- **Visible errors**: module load errors are no longer discarded with `2>/dev/null`.
- **Fixes**: `system.bash` shellcheck-clean (`upgrade`/`newrecs` forward arguments, `print_distro_logo` printf), `BAT_THEME` typo (`${BAT_THEME:AyuDark}` left it empty), `MANWIDTH` and `EDITOR` fallbacks, `stty` only on a terminal.
- **Docs**: rewrote `modularshell/README.md` and `DOCUMENTATION.md`, updated the man page, MODULES.md and TROUBLESHOOTING.md.
- **Tests**: `test_modularshell.bats`, `test_text_mods.bats`, `test_user_functions.bats`, `test_system_functions.bats`.
- **Left alone on purpose**: the `ls | less` aliases.

## Earlier Completed Work (merged from TODO.md)
- Full install on real hardware: validated man pages, menu flow, sudo operations, and network installs.
- temp/ triage: deleted superseded git-setup.sh and broken test-vscode-setup.sh.
- Post-menu integration: npm, cargo, vim-config, theming, flatpak, vscode, modularshell, git-config are now selectable menu items under "Setup & Configuration" instead of running unconditionally.
- Menu performance overhaul: cached group counts eliminate per-render subprocess forks; render cost is now zero.
- Menu visuals: ANSI colors, clear on render, unicode box-drawing table, color-coded columns.
- --dry-run fix: no longer forces --yes; flags are independent.
- Install summary: aggregate "Packages" row with totals; unavailable packages shown on request.
- shellcheck -x clean: fixed SC2004 warnings and stale shellcheck source= paths.
- Dry-run matrix: `tests/scripts/test_dry_all_pm.sh` ran clean with logs in `tests/test_dry_results/`.
- Theming assets install: Wired `theming/install_fonts-wallpapers.sh` into `install.sh`.
- Input validation: Hardened submenu parsing (whitespace, duplicates, and aliases).
- Library consolidation: Standardized helper sourcing via `script_dir` and `libs/`.
- Optional package lists: Added `packages/npm.txt` and `packages/cargo.txt` templates.
- Menu navigation: Added explicit `back/all` hints and `q/quit/exit` main-menu alias.
- Package list maintenance: Sorted `packages/pkg-list.txt` within groups.
- Optional package list docs: Updated installer docs to mention npm/cargo lists.
- Full install attempt: Ran `./install.sh --yes` in sandbox; blocked by sudo/no-new-privileges, home write permissions, and network restrictions.
- Documentation refresh: Updated README, INSTALLER, AGENTS_GUIDE, and module docs to reflect current CSI layout.

## Cleanup (December 18, 2026)
- Removed `system/` (Bluetooth, LightDM and printer installers): unused, nothing called them.
- Merged `TODO.md` into this log; the open items live under **Next Steps** above.
- Removed `setup/optional_tools.sh`, an older standalone helper menu that `install.sh` never called (it also downloaded installers from an external repo). Recoverable from git history.
- Added `|| exit 1` to the `cd` in the standalone branches of `functions/{cargo,npm,theming,vim-config}.sh`.

## Installer Fixes from the Install Log (December 18, 2026 -> branch `installer-fixes`)
Found by parsing `modularconfig-install.log` (two real runs, June 9 apt and June 12 pacman).
- **apt availability check was a no-op**: `apt-cache policy` prints nothing and exits 0 for an unknown name, so it passed as available and one bad name sank its whole `apt install` (13 of 14 groups failed in the June 9 run). It now requires a real `Candidate:` version.
- **`bat` → `batcat` mapping removed**: `batcat` is the binary name; the package is `bat`.
- **Failures are explained**: package commands go through `run_logged`, which copies stderr into the log as timestamped lines (`<ts>      | <line>`), plus a `FAILED (exit N)` line. A failed batch is retried one package at a time; the summary names the failed packages; the installer exits 5.
- **pacman**: one `-Syu` per run instead of one per group, then `-S --needed`. Name mappings added: `pkg-config` → `pkgconf`, `netcat` → `openbsd-netcat`, `libreoffice` → `libreoffice-fresh`. `map_name` is now one `case` table.
- **AUR helper option**: first row of the main menu on pacman (hidden with `--no-aur`); choose yay or paru (`install_aur_helper` in `libs/aur_helper.bash`; builds `yay-bin`/`paru-bin` in `~/.cache/modularconfig/aur/`). "Install all" installs it first so AUR-only packages resolve.
- `PKG_LIST` env var overrides the group list (used by the tests).
- **Tests**: `tests/bats/test_installer_fixes.bats` (15 tests, stubbed package managers). Mutation-checked: the old apt check, the batcat mapping, per-group `-Syu`, the pkgconf mapping and the one-by-one retry each make a test fail.
- **bat**: default `BAT_THEME` is now `1337` (was `AyuDark`). `bat-extras` added to the Shell Tools group, and `modularshell/install.sh` now offers it on pacman even when bat is already installed (before, it was only installed alongside a fresh bat). `modularshell/install.sh` only runs `main` when executed, so tests can source it.
- **Menu failure report**: after each menu action, if a package failed (or was unavailable) the menu now prints it with the package manager's last error line and waits for Enter, instead of clearing the screen at once. Clean installs don't pause. `_PKG_FAILED_WHY` holds the reasons; `menu_report` in `install.sh`.
- **Summary alignment**: `_strip_ansi` in `functions/summary.sh`; tput's reset is `ESC ( B ESC [ m`, which the old width calculation left in (rows drifted by 3 per reset). `tests/bats/test_summary.bats`.
- **Root and AUR helpers**: yay/paru/makepkg refuse to run as root, so as root `apply_aur_helper` returns no helper and the installer uses plain `pacman` (a root-only Arch container used to fail every group with "Avoid running yay as root/sudo"). The AUR Helper menu row is hidden as root. Menu cells: the multibyte `─` placeholders moved out of `%9s`/`%13s` (printf pads by bytes).

## Arch container test run (December 19, 2026)
Found by parsing the log of a non-root Arch container run (yay, `builder` user, several Ctrl+C presses).
- **Ctrl+C did not stop the installer.** yay catches SIGINT and exits 1, so the loop logged the interrupted package as failed, then tried every remaining package (each dying at once with exit 141, SIGPIPE) and blamed them all. `install.sh` now traps INT, logs `Interrupted (Ctrl+C); stopping` and exits 130.
- **pacman names that are gone or wrong**: `atk` -> `at-spi2-core`, `gdk-pixbuf` -> `gdk-pixbuf2` (the AUR package of that name is a 0.22 source build that does not compile), `mysql` -> `mariadb`, `redis` -> `valkey`, `wireshark` -> `wireshark-qt`, `mongodb` -> `mongodb-bin` (the AUR source package is a 13,000-step Bazel build, which is why it was interrupted), plus `g++` -> `gcc`, `gpg` -> `gnupg`, `sqlite3` -> `sqlite`.
- **Log cosmetics**: `IFS` is newline, so `${missing[*]}` and the git config `RUN:` lines put one word per log line. Joined with the `words` helper / a local `IFS`.
- **Dropped from the list**: `virt-p2v`, `virt-v2v` and `virt-v2v-bash-completion`. They need the AUR `nbdkit`, whose `check()` fails inside the container, and they are not used.
- Tests: three new cases in `tests/bats/test_installer_fixes.bats` (mappings, log joins, Ctrl+C with a stub that behaves like yay). The Ctrl+C test fails without the trap.

## Menu order (December 19, 2026)
- Front page rows are now ModularShell (1), Vim Config (2), AUR Helper (3, pacman only), then the package groups. The two modules no longer repeat under Setup & Configuration. "Install all" still runs the modules in `MODULE_FUNCS` order. `menu_module_row` draws module rows.
- Gotcha: `IFS` is newline, so `" ${arr[*]} "` joins on newlines; the membership check uses `words`.

## Distro container tests (December 20, 2026)
- **apt and dnf name mappings** added to `map_name`; the full table is in `docs/PACKAGES.md`. `dnf:fd-find` → `fd` was backwards for a list that says `fd`, and is now `fd` → `fd-find`. The unused `pacman` and `zypper` `fd-find` cases went with it.
- **Dropped from the list**: `neotop` and `virt-bridge-setup`.
- **Reformat**: `install.sh` and `functions/git-config.sh` run through `shfmt`.
- **Container files**: `tests/Dockerfile.{arch,debian,fedora,ubuntu}`, their package lists and `*-run.sh` scripts.
