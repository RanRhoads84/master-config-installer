---
category: documentation
SubCategory1: vim-config
SubCategory2: installer
description: Explains the CSI Vim module - what it installs, how the config is laid out, and how to use and maintain it
source: vim-config/install.sh, vim-config/depends.sh, vim-config/vim/
tags:
  - vim
  - installer
  - dotfiles
title: Vim Config
date created: 2026-12-18
date modified: 2026-12-18
aliases:
  - vim-config
---

# Vim Config

The Vim module of ModularConfig Suite (CSI). It installs the dependencies Vim's
plugins need, copies a complete Vim configuration into `~/.config/vim`, and
bootstraps the plugins so the first launch is ready to use.

## Quick start

From the repo root, through the main installer (choose **Vim Config** in the
Setup menu):

```bash
./install.sh --dry-run          # preview first
./install.sh                    # then run it for real
```

Or run the module directly:

```bash
cd vim-config
./install.sh                    # installs missing dependencies, then config + plugins
./install.sh --no-deps          # skip the dependency step
./depends.sh                    # dependencies only
```

`install.sh` runs `depends.sh` first, so it works on its own. When every tool is
already on `PATH`, `depends.sh` does nothing and never asks for sudo.

## What it does

| Step | Script | Behavior |
|------|--------|----------|
| 1. Dependencies | `depends.sh` | Skips everything if the tools are already on `PATH`. Otherwise one package-manager transaction (apt, dnf/yum, pacman, zypper, apk, brew). No `-Syu` on pacman. |
| 2. Config files | `install.sh` | Copies `vim/` to `${XDG_CONFIG_HOME:-~/.config}/vim`. No network is needed for the config itself. |
| 3. `~/.vimrc` shim | `install.sh` | Writes `source ~/.config/vim/vimrc` only if `~/.vimrc` does not exist, because Vim older than 9.1 does not look in `~/.config/vim`. |
| 4. Plugins | `install.sh` | Runs Vim headless once so the loader clones plugins and runs `npm ci && npm run build` for those that need it. Needs network. |
| 5. Hexokinase | `install.sh` | Builds `vim-hexokinase` with `make` when `go` is present. Warns and skips otherwise. |

### Existing config handling

- `~/.config/vim` is a git repo: left untouched. It is your working copy.
- `~/.config/vim` is a plain directory: moved to `~/.config/vim.bak.<timestamp>`
  and replaced. `plugged/` is re-cloned because it lived in the moved directory.
- `~/.vimrc` exists: not modified. It takes precedence over the XDG path, so
  the installer warns you to add `source ~/.config/vim/vimrc` to it.

### Failure behavior

- A missing hard dependency (`git`, `vim`, `rg`, `fzf`, `fd`, `node`, `npm`)
  fails `depends.sh`.
- A missing `go` or `make` only costs `vim-hexokinase`, so it warns.
- A failed plugin bootstrap warns and continues. Open Vim once while online to
  finish.

## Dependencies

| Tool | Why |
|------|-----|
| `git` | Clones plugins |
| `vim` 9.1+ with `+job` and `+clipboard` | 9.0.0438+ is required by coc.nvim. 9.1+ finds `~/.config/vim/vimrc` natively. Debian's plain `vim` lacks clipboard support. |
| `node` 22+ and `npm` | Builds coc.nvim and coc-cspell-lite. copilot.vim runs on node. |
| `go` and `make` | Builds vim-hexokinase (optional) |
| `ripgrep`, `fzf`, `fd` | fzf.vim file and grep search. Debian/Ubuntu ship `fd` as `fdfind`, so `depends.sh` links it to `~/.local/bin/fd`. |
| `gcc`, `curl` | Native builds and downloads |
| A Nerd Font | vim-devicons glyphs. The `theming/` module can install one. |

`depends.sh` does not manage `nvm`. Any `node` already on `PATH` counts as
present.

## Layout

The repo copy in `vim-config/vim/` is the source the installer copies from.

```text
~/.config/vim/
├── vimrc            # entry point; sources the files below
├── plugins.vim      # plugin loader and the plugin list
├── ui.vim           # appearance
├── settings.vim     # options
├── keybinds.vim     # key mappings (leader is Space)
├── coc.vim          # coc.nvim completion setup
├── coc-settings.json
├── plugger.vim      # older plugin helper, not sourced by vimrc
├── colors/          # extra color schemes
└── plugged/         # plugins, created on first run (not in the repo)
```

## Plugins

`plugins.vim` is a small custom loader. `s:ensure('user/repo')` shallow-clones
a plugin from GitHub on first run, builds it if it has a `package.json`, and adds
it to `runtimepath`.

| Group | Plugins |
|-------|---------|
| Own forks | `vim-mdrender`, `vim-hexokinase`, `coc-cspell-lite`, `nerdtree-git-plugin` |
| Color schemes | jellybeans, ayu, vim-code-dark, vim-github-dark, darkdevel |
| Search | `fzf`, `fzf.vim` |
| UI | vim-airline and themes, vim-startify, vim-colorscheme-icons |
| File tree | NERDTree, vim-devicons, nerdtree syntax highlight |
| Git | vim-gitgutter, vim-gitbranch, vim-fugitive |
| Coding | coc.nvim, copilot.vim, vim-indent-guides, vim-surround, auto-pairs |

### Updating plugins

The repo does not ship `plugged/`. Plugins are cloned the first time Vim runs, so
a fresh install already has the latest commits. After that they update in the
background at most once a week (a stamp file at `plugged/.last_update` tracks
it); only plugins whose commit changed are rebuilt, and coc.nvim restarts if any
did. To update right now, run `:PlugUpdate`. The installer never updates plugins
itself.

## Key bindings

The leader key is `Space`.

| Keys | Action |
|------|--------|
| `<leader>w` / `wq` / `q` / `qq` | Save / save and quit / quit / quit without saving |
| `<leader>←↓↑→` | Move between panes |
| `<leader>]` / `[` / `\` | Next / previous / close buffer |
| `<leader>=` `>` `<` `+` `-` | Equalize / widen / narrow / heighten / shorten panes |
| `<leader>t` | NERDTree: toggle, landing on the current file |
| `<leader>tt` | NERDTree: plain toggle |
| `<leader>cd` | Open netrw (`:Ex`) |
| `<leader>x` | `chmod +x` the current file |
| `<leader>rl` | Reload `~/.config/vim/vimrc` |
| `<leader><leader>` | Source the current file |
| `<leader>ff` / `fo` / `fb` / `bb` | fzf: files / history / buffers / buffers |
| `<leader>fq` / `fh` | fzf: quickfix list / help tags |
| `<leader>fs` | `:Rg` the word under the cursor |
| `<leader>fg` | `:Rg` with a prompt |
| `<leader>fc` | `:Rg` the current file name (no extension) |
| `<leader>fi` | fzf files in `~/.config/vim` |
| `<leader>ca` | coc: code actions at the cursor |
| `<leader>qf` | coc: apply the preferred fix |
| `<leader>fm` | `:Autoformat` (the plugin is currently commented out) |

`<Esc>` is mapped to nothing in normal mode, which prevents an accidental
escape from closing a window.

## Spell checking

`coc-cspell-lite` is a trimmed fork of coc-cspell built on current `cspell-lib`.
It bundles the Rust, crates, Python, HTML, CSS, TypeScript, C++, Lua and Docker
dictionaries, so `coc-settings.json` only lists them by name in
`cspellLite.dictionaries` and holds your own words in `cspellLite.words`. There
are no machine-specific dictionary paths.

## Known issues

- `plugger.vim` is not sourced by `vimrc`.
- Plugin bootstrap needs network. Offline, the config installs but plugins
  appear on the next online launch.

## Troubleshooting

| Symptom | Fix |
|---------|-----|
| coc.nvim errors about a missing `build/index.js` | Needs `node` 22+. Open Vim online, or run `npm ci && npm run build` in `plugged/coc.nvim`. |
| No hex color previews | `go` was missing at install time. Install it and run `make hexokinase` in `plugged/vim-hexokinase`. |
| Vim ignores the new config | A `~/.vimrc` exists without the `source` line. Add `source ~/.config/vim/vimrc`. |
| `fd` not found on Debian/Ubuntu | Put `~/.local/bin` on `PATH`. |

## Testing the installer safely

Run it against a throwaway home so your real config is never touched:

```bash
export HOME="$(mktemp -d)"
IGNORE_PKG_DB=1 ../install.sh --dry-run --yes
./install.sh
```

The repo-wide dry-run harness is `tests/scripts/test_dry_all_pm.sh`.
