# Packages

CSI reads package groups from `packages/pkg-list.txt`.

## File format (`packages/pkg-list.txt`)

- Group headers are comment lines starting with `#`.
- Each non-empty, non-header line is a package name.

Example:

```text
# Shell Tools
bash
fzf
ripgrep

# Development Tools
git
make
```

The header text is the **group name** you select in the menu and must match `--groups` values.

## Package managers

The installer supports:

- `apt`
- `dnf`
- `pacman` (uses an AUR helper — `yay` or `paru` — when one is installed, so AUR packages resolve transparently alongside official repos)
- `zypper`

You can override detection:

```bash
./install.sh --pm dnf
```

On Arch, the helper is auto-detected. Force a specific one with `AUR_HELPER=paru ./install.sh`, or disable AUR with `--no-aur` (or `USE_AUR=0`) to stay on official repos only.

If no helper is installed, AUR-only packages are skipped, and the third row of the main menu (after ModularShell and Vim Config) is **AUR Helper (yay/paru)** whenever pacman is detected (hidden with `--no-aur`). Pick it, then choose yay or paru; "Install all" does this first. It installs `git` and `base-devel`, clones `yay-bin` / `paru-bin` from aur.archlinux.org into `~/.cache/modularconfig/aur/`, and builds it with `makepkg -si`. The build needs sudo and a normal (non-root) user.

**As root there is no AUR helper:** yay, paru and `makepkg` refuse to run as root, so the installer stays on plain `pacman` (official repos only), skips AUR-only packages, and hides the AUR Helper row. Run it as a normal user to use AUR packages. This is what you hit in a root-only container.

On pacman the installer runs one `pacman -Syu` per run, then installs each group with `-S --needed`.

## Package name mapping

Some package names differ between distros. The `map_name` table in `install.sh` translates the name in `pkg-list.txt`; `—` means the name is used unchanged. `zypper` has no mappings.

| Name in list | `apt` | `dnf` | `pacman` |
|---|---|---|---|
| `atk` | `libatk1.0-dev` | — | `at-spi2-core` |
| `cairo` | `libcairo2-dev` | — | — |
| `fd` | `fd-find` | `fd-find` | — |
| `g++` | — | — | `gcc` |
| `gdk-pixbuf` | `libgdk-pixbuf-2.0-dev` | `gdk-pixbuf2` | `gdk-pixbuf2` |
| `glib2` | `libglib2.0-dev` | — | — |
| `gnupg` | — | `gnupg2` | — |
| `gnutls` | `gnutls-bin` | — | — |
| `go` | `golang-go` | `golang` | — |
| `gpg` | — | — | `gnupg` |
| `gtk3` | `libgtk-3-dev` | — | — |
| `libreoffice` | — | — | `libreoffice-fresh` |
| `mesa` | `libgl1-mesa-dev` | `mesa-libGL` | — |
| `mongodb` | — | — | `mongodb-bin` |
| `mysql` | `default-mysql-server` | — | `mariadb` |
| `netcat` | `netcat-openbsd` | — | `openbsd-netcat` |
| `nextcloud-client` | `nextcloud-desktop` | — | — |
| `ninja` | `ninja-build` | `ninja-build` | — |
| `npm` | — | `nodejs-npm` | — |
| `openssh` | `openssh-client` | — | — |
| `pango` | `libpango1.0-dev` | — | — |
| `pkg-config` | — | — | `pkgconf` |
| `redis` | — | `valkey` | `valkey` |
| `sqlite3` | — | `sqlite` | `sqlite` |
| `tldr` | `tldr-py` | — | — |
| `virt-firmware` | — | `python3-virt-firmware` | — |
| `virt-win-reg` | `libguestfs-tools` | — | — |
| `wireshark` | — | — | `wireshark-qt` |

On `apt`, the build libraries map to their `-dev` packages. `bat` stays `bat` (`batcat` is only the binary name Debian gives it).

If you add packages that have different names across distros, add a line to the `map_name` table in `install.sh`. A name that doesn't exist on the target distro is skipped and listed as unavailable; it no longer sinks the rest of its group.

The group list can be pointed elsewhere with `PKG_LIST=/path/to/list.txt` (the tests use this).

## Installed package detection

CSI tries to avoid reinstalling packages by checking the package DB:

- `apt`: `dpkg -s`
- `pacman`: `pacman -Qi` (covers AUR packages — they live in the same local DB)
- `dnf/zypper`: `rpm -q`

It also treats an existing command in `$PATH` as “installed” as a fallback.

To skip all package DB checks:

```bash
IGNORE_PKG_DB=1 ./install.sh --dry-run --yes
```

## Optional npm/cargo lists

If these files exist, CSI prompts to install them:

- `packages/npm.txt` — each line is passed to `npm install -g <pkg>`
- `packages/cargo.txt` — each line is passed to `cargo install <pkg>`

Both files ignore blank lines and `#` comments.
