# ModularShell Reference

Reference for the files, commands and behavior of ModularShell. For installation
and a short tour, see [README.md](README.md). Inside the shell, `als [term]` and
`shelp [term]` always show the live alias and function lists.

## File Structure

```
~/.bashrc                 # bootstrap (from modularshell/bashrc.example)
~/.bashrc.local           # yours; created from bashrc.local.example, never overwritten
~/.config/bash/
├── aliases.bash          # command shortcuts
├── bat.bash              # bat theme and aliases (installed only when bat exists)
├── fzf.bash              # fzf defaults, vf, fkill
├── keybinds.bash         # readline bindings, all commented out
├── prompt.bash           # prompt and git branch helper
├── libs/                 # shared helpers (text_mods.bash, color_setaf.bash, ...)
└── functions/
    ├── help.bash         # als, shelp
    ├── system.bash       # package helpers, sysinfo, myip, psg, ...
    └── user.bash         # mkcd, extract, calc, backup, wake, repo-sync, ...
```

Load order: `~/.bashrc` sets shell options, history and the `PATH` helpers, then
sources `~/.config/bash/*.bash` (alphabetical), then `functions/*.bash`, then
completion, the welcome text, and finally `~/.bashrc.local`. A file that fails to
load prints bash's own error followed by `⚠ Warning: Error loading <path>`.

## Aliases

Run `als` for the live list; these are the groups in `aliases.bash`.

| Group | Aliases |
|-------|---------|
| Navigation | `..`, `...`, `....`, `-` (cd -) |
| Listing | `l`, `ls`, `la`, `lt`, `ltt`, `L`, `ll` via `eza` (flags kept in the `EZA_*` arrays at the top of the file); `exa` and plain `ls` fallbacks |
| File operations | `cp -iv`, `mv -iv`, `rm -Iv`, `mkdir -p` |
| System info | `biggest`, `df` (dysk), `free`, `mem`, `cpu` |
| Network | `myip`, `ports`, `listening` |
| Git | `g`, `gs`, `gaa` (add), `ga` (add -A), `gcm` (commit), `gc` (commit -m), `gp`, `gpu`, `gpl`, `gco`, `gb`, `gd`, `gl`, `gclone` |
| Config files | `bashrc`, `bashlocal`, `vimrc`, `config-bash`, `reload-bash` |
| Directory shortcuts | `gvim`, `gbash`, `gconfig`, `gdown`, `gdoc`, `gvid` |
| Utilities | `x`, `c`, `h`, `j`, `which`, `now`, `week`, `grep` (color), `k9`, `killall`, `ff`, `py` (uv run), `python`, `codeburn` |
| bat (when installed) | `cat`, `catp`, `bless`, `bn`, `bshow`, `batlog`, and bat-extras aliases where those binaries exist |

`ls`, `lt`, `ltt`, `L` and `ll` pipe through `less`. Use `command ls` or `eza`
directly when you need to pipe the listing elsewhere.

## Functions

### `functions/user.bash`

| Function | Does |
|----------|------|
| `mkcd <dir>` | Create a directory and enter it |
| `pwd-gen [len] [chars]` | Random password; default 12 characters |
| `path` | Print `PATH`, one numbered entry per line |
| `dirsize [dir]` | Size of a directory |
| `hgrep <term>` | Search command history |
| `extract <file>` | Extract tar.gz/bz2/xz, zip, rar, 7z, gz, bz2, Z and more |
| `calc <expr>` | Calculator (python3, or bc as a fallback) |
| `backup <path>` | Timestamped copy: `name.<YYYYMMDD_HHMMSS>.bak` |
| `wake <name>` | Wake-on-LAN for a host in the `users` array (see below) |
| `repo-sync` | Sync your GitHub forks with `gh repo sync` |

`wake` reads the `users` array, which ships empty. Define your hosts in
`~/.bashrc.local`, in the format `["name"]="ip mac"`, so addresses stay out of the repo:

```bash
declare -A users=(
    ["nas"]="192.168.1.10 aa:bb:cc:dd:ee:ff"
)
```

### `functions/system.bash`

| Function | Does |
|----------|------|
| `pkg_init` | Detects the package manager and defines the wrappers below (runs at startup) |
| `install`, `remove`, `search`, `info` | Install, remove, search, show a package |
| `update`, `upgrade`, `uplist`, `autoremove` | Refresh, upgrade, list upgradable, remove unused. `upgrade` passes its arguments through |
| `newrecs`, `refresh`, `patches` | zypper only |
| `install_tools` | Install fzf and ripgrep if missing |
| `psg <name>` | Grep the process list |
| `sysinfo`, `system_overview` | System summaries |
| `myip` | Internal and external IP address |
| `print_distro_logo` | `fastfetch` logo, or a one-line notice if it is missing |
| `command_exists <cmd>` | Is a command on `PATH` |

Supported package managers: apt, dnf, pacman (uses yay or paru when present), zypper, apk, xbps.

### `functions/help.bash`

- `als [term]`: search aliases; fzf picker when no term is given and fzf exists.
- `shelp [--aliases|--functions] [term]`: browse aliases and functions, with sections.

Both honor `NO_COLOR`.

### Others

- `fzf.bash`: `vf` (pick files with a bat preview and open them in `$EDITOR`), `fkill [signal]` (pick processes to kill).
- `bat.bash`: sets `BAT_THEME` to `1337` unless you already set it (override in `~/.bashrc.local`; `bat --list-themes` lists the rest). bat-extras aliases (`bd` batdiff, `bgrep` batgrep, `bwatch` batwatch, `pbat` prettybat) appear only when those binaries exist. `help <cmd>` renders `<cmd> --help` through bat. It shadows bash's builtin `help`; use `builtin help` for the original.

## Shell Options

`~/.bashrc` enables `histappend`, `checkwinsize`, `cdspell`, `dirspell`, `autocd`,
`globstar`, `nocaseglob` and `extglob`, and runs `stty -ixon` on terminals so Ctrl+S
and Ctrl+Q no longer freeze output.

## History

- 10,000 commands in memory, 20,000 saved; duplicates and common commands ignored; timestamps on.
- Every prompt runs `history -a; history -c; history -r`, so shells share history immediately.
  The hook is added once, so reloading does not stack copies.

## Environment

- `EDITOR`/`VISUAL`: `vim`, falling back to `vi`, then `nano`.
- `PATH`: managed in `~/.bashrc.local` with `path_prepend` and `path_append`. They skip
  missing directories and entries already present, so `source ~/.bashrc` is safe to repeat.
- `LESS`, `LANG`, `LC_ALL`: sensible defaults (UTF-8 locale when available).
- `MANWIDTH`: terminal width, 80 without a terminal (set by `bat.bash`).

## Key Bindings

`keybinds.bash` ships with all bindings commented out, so ModularShell adds none. With
fzf installed you get its defaults: Ctrl+R (history), Ctrl+T (files), Alt+C (directories).
Uncomment lines in `keybinds.bash` to add, for example, history search on the arrow keys.

## Prompt

Date and time, user (with `-ssh` in red over SSH), host, working directory and the git
branch with `*` when the tree is dirty. Every color is wrapped in `\[ \]` so readline
measures the prompt correctly and long lines wrap and edit cleanly.

## Colors

`libs/text_mods.bash` is the color layer the installers and your own scripts can source:
`RED`, `BRIGHT_CYAN`, `BG_YELLOW`, `BOLD`, `DIM`, `NC`, `NO_BOLD`, and so on. Values
come from `tput`, so they follow `$TERM`. It also loads all 256 colors
(`color_setaf.bash`, names like `GREY50` and `BG_DARK_ORANGE`) and the modifiers in
`mod_setaf.bash`. Under `NO_COLOR`, with `TERM` unset or `dumb`, or without `tput`, every
variable is defined but empty, and sourcing never fails under `set -e`.

## Installation

See [README.md](README.md#-installation). In short: `./install.sh [--yes] [--no-confirm]
[--dry-run]`. The installer moves your old `~/.config/bash` and `~/.bashrc` into
`~/.config/bash.backup.<timestamp>/` (the old `.bashrc` as `.bashrc.home`), installs the
new files, seeds `~/.bashrc.local` from the template only if it is missing, and installs
the man page. The main installer (`./install.sh` at the repo root) runs this same script.

## Customization

- **New module:** add a `.bash` file to `~/.config/bash/` or `~/.config/bash/functions/`.
- **Machine settings and secrets:** `~/.bashrc.local`. It is gitignored in this repo; the tracked
  template is `modularshell/bashrc.local.example`.
- **Change a function:** edit the file under `~/.config/bash/functions/`.

## Project Info

- **Author**: JustAGuyLinux (YouTube)
- **Repository**: https://codeberg.org/justaguylinux/master-config-installer
- **License**: MIT

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| `⚠ Warning: Error loading <path>` at startup | Bash printed the reason on the line above it. Fix or delete that file. |
| Config does not load | `source ~/.bashrc`; confirm `~/.config/bash` exists. |
| `PATH` has duplicate entries | Replace `export PATH="dir:$PATH"` in `~/.bashrc.local` with `path_prepend dir`. |
| `wake: No wake hosts configured` | Define the `users` array in `~/.bashrc.local`. |
| Colors look wrong or are missing | Check `echo $TERM`; `NO_COLOR` disables all colors. |
| `man modularshell` not found | Add `~/.local/share/man` to `MANPATH`. |

### Restore your old setup

```bash
ls -d ~/.config/bash.backup.*
backup=$(ls -d ~/.config/bash.backup.* | tail -1)   # newest backup
rm -rf ~/.config/bash
mv "$backup" ~/.config/bash
mv ~/.config/bash/.bashrc.home ~/.bashrc
source ~/.bashrc
```

## Technical Details

- Requires Bash 4.0+ (associative arrays) on Linux. macOS and WSL work with minor adjustments.
- Optional: fzf, ripgrep, eza/exa, bat, fd, fastfetch, dysk, uv, wakeonlan, gh.
- Tests: `bats tests/bats/test_modularshell.bats` (installer, reload, load errors),
  `test_text_mods.bats`, `test_user_functions.bats`, `test_system_functions.bats`, `test_help.bats`.
