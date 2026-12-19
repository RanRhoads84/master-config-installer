# Troubleshooting

## First steps

- Re-run with `--dry-run` and review the log:

```bash
./install.sh --dry-run --log /tmp/csi.log
less /tmp/csi.log
```

- If the installer appears to “skip” packages, check whether they are already installed (CSI intentionally skips installed packages).

## Package not found / missing in repos

CSI checks repository availability per package and will skip packages it can’t find.

What to do:

- Confirm you’re on the expected distro / repos are enabled.
- Search your distro’s package name and update `packages/pkg-list.txt` accordingly.
- If the name differs by distro, add a line to `map_name` in `install.sh`.
- AUR-only package on Arch (for example `cheat`, `mongodb`)? Install a helper with the third row of the main menu, **AUR Helper (yay/paru)**.

## "Avoid running yay as root/sudo"

yay and paru refuse to run as root (so does `makepkg`). Run `./install.sh` as your normal user: it calls `sudo` itself where needed. If you are in a container that only has root, create a user first (`useradd -m -G wheel builder`, give it passwordless sudo, run the installer as `builder`). Run as root, the installer now uses plain `pacman` and skips AUR-only packages.

## An install step failed

The installer exits 5 and the summary lists the failed packages. The package manager's error text is in the log, as timestamped lines starting with `|`:

```bash
grep -E 'FAILED|Failed to install|\| ' modularconfig-install.log
```

A failed group is retried one package at a time, so only the bad package is left out.

## Package DB checks are slow or failing

Disable package database checks:

```bash
IGNORE_PKG_DB=1 ./install.sh --dry-run --yes
```

(Useful in CI, containers, or minimal environments.)

## Flatpak setup issues

- CSI follows the official Flatpak setup approach and adds Flathub to the **user** scope.
- If Flatpak isn’t available via your package manager, use the distro-specific steps:
  - https://flatpak.org/setup/

## VS Code setup

- Repo setup is supported for `apt`, `dnf`, `zypper`, and `pacman`. On pacman-based systems, CSI prompts you to choose between the AUR build and the OSS build.
- If `code` is already installed, CSI skips repository configuration.

## Vim-config step fails

The optional Vim step runs `vim-config/install.sh`, which runs `vim-config/depends.sh` first.

If it fails:

- review the installer log to see which dependency or command failed
- run `vim-config/depends.sh` alone to isolate a package problem, or `vim-config/install.sh --no-deps` to isolate a config or plugin problem
- see `vim-config/README.md` for per-symptom fixes (coc.nvim build, hexokinase, `~/.vimrc`)

## ModularShell step fails

The step runs `modularshell/install.sh` (the same script you can run directly).

- Preview without changing anything: `modularshell/install.sh --dry-run`.
- Your old `~/.config/bash` and `~/.bashrc` are moved, never deleted, to
  `~/.config/bash.backup.<timestamp>/` (the old `.bashrc` as `.bashrc.home`). See
  `modularshell/DOCUMENTATION.md` for the restore steps.
- A module that fails to load at shell start prints `Warning: Error loading <path>` after bash's own error message.
- With no terminal and no `--yes`, the installer cancels instead of installing.

## Getting more detail

Use the trace harness:

```bash
tests/scripts/trace_dry_all_pm.sh
```

Or run with shell tracing manually:

```bash
bash -x ./install.sh --dry-run --yes --log /tmp/csi-trace.log
```
