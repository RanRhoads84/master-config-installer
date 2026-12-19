# Usage

## Quick start

```bash
# Preview what would happen (no changes)
./install.sh --dry-run

# Interactive (choose groups / per-group packages)
./install.sh

# Non-interactive: install specific groups
./install.sh --groups "Shell Tools,Development Tools" --yes
```

Notes:

- `--dry-run` and `--yes` are independent flags. Dry-run prints commands without executing them but does not skip prompts on its own.
- The installer writes a log file (default: `<repo>/modularconfig-install.log`).

## Command-line options

`./install.sh --help` prints the authoritative list. Common options:

- `--dry-run` — print commands but don’t execute them.
- `--yes` / `-y` — assume yes to prompts.
- `--groups <list>` — comma-separated group names (must match headers in `packages/pkg-list.txt`).
- `--pm <name>` — override package manager detection (`apt|dnf|pacman|zypper`).
- `--no-aur` — on pacman, do not use an AUR helper (yay/paru); restricts installs to official repos.
- `--log <file>` — change log path.

Exit status: `0` success, `1` bad arguments, `3` package list missing, `4` no install command, `5` one or more installs failed (the log says which and why).

Environment variables:

- `AUR_HELPER` — force a specific AUR helper binary (e.g. `AUR_HELPER=paru ./install.sh`).
- `USE_AUR=0` — same effect as `--no-aur`.

## What the installer does (high level)

1. Detects a package manager (or uses `--pm`).
2. Loads package groups from `packages/pkg-list.txt`.
3. Presents a colored, unicode table menu with two sections:

   **Package groups** (11 groups: Build Dependencies, Database, Development Tools,
   Network Tools, Office & Productivity, Programming Languages, Security Tools, Shell Tools, System Monitoring,
   System Tools, Virtualization) — each row shows how many packages in the group are
   already installed vs. not yet installed.

   The first rows are **ModularShell**, **Vim Config** and (pacman only)
   **AUR Helper (yay/paru)**. **Setup & Configuration** holds the other 6 modules: npm, Cargo,
   Theming Assets, Flatpak, VS Code, Git Config — selecting a module runs its
   handler from `functions/` immediately and returns to the menu.

4. Selecting a package group opens a submenu: install all packages in the group, or
   pick individual packages.
5. "Install all groups and run setup" installs every package group and all setup
   modules, then exits.
In the menu, a failed or unavailable package is reported right after the install (with the package manager's last error line) and the menu waits for Enter before redrawing. A clean install does not pause.

6. After the menu, prints a colored install summary: per-module status rows, an
   aggregate Packages row (N installed, N already installed, N failed), a totals line,
   the names of any packages that failed, and an opt-in prompt to list unavailable
   packages. The installer exits 5 if anything failed.

If a group install fails (apt, pacman and dnf abort the whole transaction over one bad
package), CSI retries the packages one at a time, so the rest still install and the
bad one is named. The package manager's error output is copied into the log as
timestamped lines starting with `|`.

## Logs

Default log file is created in the repo root:

- `<repo>/modularconfig-install.log`

To change it:

```bash
./install.sh --log /tmp/csi-install.log
```

## Safety

- Many actions run via `sudo`.
- Use `--dry-run` first on a new machine.
- If package database checks are slow or problematic, you can bypass them:

```bash
IGNORE_PKG_DB=1 ./install.sh --dry-run --yes
```
