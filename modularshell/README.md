![Made for Debian](https://img.shields.io/badge/Made%20for-Debian-A81D33?style=for-the-badge&logo=debian&logoColor=white)

# 🧈 ModularShell

A smooth, modular Bash configuration framework that makes your shell experience butter-smooth. ModularShell now lives inside the ModularConfig Suite (CSI) optional toolset so you can install it alongside the other helper modules without manually cloning another repository.

## ✨ Features

- **Modular Design**: One file per concern (aliases, prompt, fzf, bat, functions), loaded in order from `~/.config/bash`.
- **FZF Integration**: Fuzzy file and process pickers (`vf`, `fkill`) plus the stock fzf key bindings.
- **Git-Aware Prompt**: Current branch and a dirty marker, with colors wrapped so readline measures the line correctly.
- **Distro-Neutral Package Helpers**: `install`, `search`, `update`, `upgrade`, `remove`, `info` and friends map onto apt, dnf, pacman (with an AUR helper), zypper, apk and xbps.
- **Built-in Help**: `als` searches aliases, `shelp` browses every alias and function.
- **Safe Reloads**: `source ~/.bashrc` does not stack `PATH` entries or the history hook.
- **Visible Errors**: a module that fails to load is reported with its path, never silently skipped.

## 📦 Installation

### Recommended: Install via ModularConfig Suite

Run the main installer and pick **ModularShell** in the Setup & Configuration menu:

```bash
./install.sh --dry-run     # preview first
./install.sh
```

The main installer only wraps `modularshell/install.sh`, so both routes do exactly the same thing.

### Direct Install

```bash
cd modularshell
./install.sh --dry-run     # print what would change, change nothing
./install.sh               # asks once, then installs
source ~/.bashrc
```

| Flag | Effect |
|------|--------|
| `--yes` | No prompts at all. The optional tool installs are declined. |
| `--no-confirm` | Skip only the "Continue?" question. |
| `--dry-run` | Print every change and make none. |

`MODULARSHELL_INSTALL_CMD` overrides the package install command (the main installer uses this to pass its AUR-aware one). Without a terminal and without `--yes`, the installer cancels instead of guessing.

### What the installer does

1. Checks its source files exist (before it moves anything).
2. **Moves** your old `~/.config/bash` to `~/.config/bash.backup.<timestamp>/` and your old `~/.bashrc` into that folder as `.bashrc.home`. Nothing is deleted. A fresh machine gets no backup folder.
3. Copies the modules and `libs/` to `~/.config/bash`, and installs `bashrc.example` as `~/.bashrc`.
4. Creates `~/.bashrc.local` from `bashrc.local.example` only if you don't have one. An existing one is never touched.
5. Installs the man page to `~/.local/share/man`.
6. Offers fzf, ripgrep and eza, and bat (which also deploys `bat.bash`).

### Restoring your old setup

```bash
backup=$(ls -d ~/.config/bash.backup.* | tail -1)   # newest backup
rm -rf ~/.config/bash
mv "$backup" ~/.config/bash
mv ~/.config/bash/.bashrc.home ~/.bashrc
```

### Manual Page

```bash
man modularshell
```

## 🗂️ Structure

```
~/.bashrc                 # bootstrap: shell options, history, PATH helpers, module loader
~/.bashrc.local           # yours: API keys, PATH additions, machine settings (never overwritten)
~/.config/bash/
├── aliases.bash          # command shortcuts (eza arrays, git, editors)
├── bat.bash              # bat theme and aliases (only installed when bat is present)
├── fzf.bash              # fzf defaults, vf, fkill
├── keybinds.bash         # readline bindings (all commented out by default)
├── prompt.bash           # prompt with git branch
├── libs/                 # shared helpers; text_mods.bash is the color layer
└── functions/
    ├── help.bash         # als, shelp
    ├── system.bash       # package helpers, sysinfo, myip, psg
    └── user.bash         # mkcd, extract, calc, backup, wake, repo-sync, ...
```

Main files load first (alphabetical), then `functions/`.

## 🎯 Core Functions

```bash
mkcd dir              # create and enter a directory
extract file.tar.gz   # extract almost any archive
backup file.txt       # timestamped copy of a file or directory
calc 2+2              # quick calculator (python3, or bc)
pwd-gen 20 'a-z0-9'   # random password: length, character set
path                  # PATH, one entry per line
dirsize [dir]         # size of a directory
hgrep term            # search history
sysinfo               # system summary
myip                  # internal and external IP
install pkg           # install with whatever package manager this machine has
als git / shelp git   # search aliases and functions
vf / fkill            # fuzzy open a file / kill a process
wake nas              # wake-on-LAN, hosts come from ~/.bashrc.local
repo-sync             # sync your GitHub forks with the gh CLI
```

## ⚙️ Configuration

### Customization

Drop a `.bash` file into `~/.config/bash/` (or `functions/`). It loads on the next shell start. A file that fails to load prints bash's own error plus `⚠ Warning: Error loading <path>`.

### Local Overrides: `~/.bashrc.local`

Machine-specific settings and secrets go here. It is sourced last, and the repo ignores it. Start from the template the installer copies, `bashrc.local.example`:

```bash
# API keys: keep them here, never in the repo
export ANTHROPIC_API_KEY="..."

# PATH: use the helpers from ~/.bashrc. They skip missing directories and
# duplicates, so reloading with `source ~/.bashrc` stays clean.
path_prepend "$HOME/.cargo/bin" "$HOME/.local/bin"
path_append  /opt/nvim-linux-x86_64/bin

# Wake-on-LAN hosts for `wake <name>` (format: "ip mac")
declare -A users=(
    ["nas"]="192.168.1.10 aa:bb:cc:dd:ee:ff"
)
```

### Colors

`libs/text_mods.bash` provides `RED`, `BRIGHT_CYAN`, `BG_YELLOW`, `BOLD`, `NC` and the other names the installers use, all built with `tput`. It also loads the full 256-color palette (`color_setaf.bash`) and the text modifiers (`mod_setaf.bash`). Values are empty under `NO_COLOR`, an unset or `dumb` `TERM`, or a missing `tput`, so sourcing never fails.

## 🚀 Key Bindings

`keybinds.bash` ships with every binding commented out, so ModularShell adds none of its own. You get bash's defaults, plus fzf's when fzf is installed: **Ctrl+R** (history), **Ctrl+T** (files), **Alt+C** (directories).

## 📋 Requirements

- Bash 4.0+
- Optional: `fzf`, `ripgrep`, `eza`/`exa`, `bat`, `fd`, `fastfetch`, `dysk` (the `df` alias), `uv` (the `py` alias), `wakeonlan` (for `wake`), `gh` (for `repo-sync`)

The installer offers fzf, ripgrep, eza and bat. On Arch it also offers bat-extras (batgrep, batdiff, batman, ...), even when bat is already installed; other distros do not package it. The main installer's "Shell Tools" group lists `bat-extras` too, and a distro without it just reports it as unavailable. Later, `install_tools` installs just fzf and ripgrep with your package manager.

## 🤝 Contributing

Contributions and fixes can be made inside this repository:

1. Fork `master-config-installer`.
2. Create a feature branch.
3. Test with `./modularshell/install.sh --dry-run`, then `bats tests/bats/` from the repo root.
4. Submit a pull request describing the change.

## 📝 License

MIT

## 🙏 Acknowledgments

- Inspired by dotfile repositories and modular shell builders.
- Built with love for terminal-first workflows.

## ☕ Support

If ModularShell has been helpful, consider buying me a coffee:

[![Buy me a coffee](https://www.buymeacoffee.com/assets/img/custom_images/orange_img.png)](https://www.buymeacoffee.com/justaguylinux)

Made with 🧈 by [JustAGuyLinux](https://www.youtube.com/@justaguylinux)
