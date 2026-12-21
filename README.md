# ModularConfig Suite (CSI)

ModularConfig Suite powers the CSI (Config Suite Installer) experience, a curated collection of installer helpers for Linux. The repository groups scripts by feature so you can immediately spot which module covers shell configuration, notes, theming, system services, and tooling.

---

## Overview

CSI is built around a single interactive installer (`install.sh`) plus a handful of trusted utility directories. Modules that include README files document their standalone behavior outside the core installer.

## Documentation

Focused docs live in `docs/`:

- [docs/README.md](docs/README.md)

## Unified Installer

This repository includes the CSI entry point: `install.sh`.

Quick examples:

```bash
# dry-run to preview actions
./install.sh --dry-run

# interactive install (choose groups)
./install.sh

# non-interactive: pick groups by name and assume yes
./install.sh --groups "Shell Tools" --yes
```

The menu opens with **ModularShell** (1), **Vim Config** (2) and, on pacman, **AUR Helper (yay/paru)** (3), followed by the **Package groups** (11 groups, each showing installed vs. not-installed counts) and **Setup & Configuration** (6 more modules: npm, Cargo, Theming Assets, Flatpak, VS Code, Git Config). Selecting a package group opens a submenu to install individual packages or the whole group. Selecting a setup module runs it immediately. "Install all groups and run setup" processes everything and exits. Use `--dry-run` first to preview commands without making changes.

The installer includes an optional vim configuration setup that installs dependencies and applies the curated vimrc from `vim-config/`.

## Manual Pages

A normal `./install.sh` run installs the suite manual page to `~/.local/share/man/man7`. Use:

```bash
man modularconfig-suite
```

Running `./modularshell/install.sh` installs the ModularShell manual page:

```bash
man modularshell
```

## Flatpak Setup

CSI can optionally walk through the official Flatpak setup steps from https://flatpak.org/setup/. When you agree, `install.sh` installs the `flatpak` package via the detected package manager (if it is not already available), adds the Flathub remote in the user scope, and runs `flatpak update --assumeyes` so the runtime catalog is up to date.

## VS Code Repository Setup

When you agree, `install.sh` follows the official guidance at https://code.visualstudio.com/docs/setup/linux to import the Microsoft signing key, add the VS Code repository, and install the `code` package for `apt`, `dnf`, or `zypper`-based systems. That means Windows-style releases are served through the native package manager and stay up to date automatically.

## Package Management

The installer uses a consolidated package list (`packages/pkg-list.txt`) organized into the same categories you see in the menu. Each header in the file (and the corresponding menu entry) covers a group such as:
- Build Dependencies
- Database
- Development Tools
- Network Tools
- Office & Productivity
- Programming Languages
- Security Tools
- Shell Tools
- System Monitoring
- System Tools
- Virtualization

Package names are automatically mapped for different distributions (e.g., `fd-find` on Debian/Ubuntu, `pkgconf` on Arch). On Arch, the third menu row, **AUR Helper (yay/paru)**, installs an AUR helper.

Notes:
- Use `--log <file>` to change the logfile location (defaults to `<repo>/modularconfig-install.log`).
- The script will attempt to skip already-installed packages and supports `apt`, `dnf`, `pacman`, and `zypper` (use `--pm` to override detection).
- Set `IGNORE_PKG_DB=1` to skip package database checks.
- Package names may vary by distribution; edit `packages/pkg-list.txt` to customize.

## Repository Structure

CSI focuses on the directories you see in this repository. Only actively maintained modules appear in the installer menu.

Modules with README files include usage notes, dependencies, and configuration tips.

### `/libs`

- Shared Bash helpers for logging, menus, and text formatting.

### `/modularshell`

- Modular Bash configuration framework plus helper functions. See [modularshell/README.md](modularshell/README.md).

### `/man`

- Manual pages for CSI and modules.

### `/packages`

- Unified package group list consumed by the installer.

### `/theming`

- Fonts + wallpaper setup plus the `Wallpapers/` asset library.

### `/tests`

- Bats suites (`tests/bats/`), dry-run harnesses and their results (`tests/scripts/`, `tests/test_dry_results/`), and per-distro container files (`tests/Dockerfile.*`).

### `/vim-config`

- Vim configuration installer used by the optional installer step.

Thanks to everyone who has contributed—ModularConfig Suite (CSI) stands on top of your scripts, configurations, and feedback.

## 🛠️ Built For

- Debian-based distros (and the broader Linux ecosystem)
- tiled/window manager users (BSPWM, Openbox, Sway, etc.)
- people who prefer modular, fast tooling that can be riffed on

---

## Testing

To test the unified installer:

1. Run `./install.sh --dry-run` to preview actions without making changes.
2. Check the log file (`<repo>/modularconfig-install.log` by default) for detailed output.
3. For non-interactive testing, use `--groups <list> --yes`.
4. To dry-run against all supported package managers, use `tests/scripts/test_dry_all_pm.sh`.
5. For verbose traces, use `tests/scripts/trace_dry_all_pm.sh` (logs land in `tests/test_dry_results/`).
6. Run the unit tests with `bats tests/bats/`.
7. Verify package installations and any npm/cargo installs in a safe environment, such as the [per-distro containers](docs/DEVELOPMENT.md#container-tests).

---

More scripts coming soon. Use what you need, fork what you like, tweak everything.
