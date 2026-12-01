# Installation Guide

This guide covers installing, updating, rolling back, and uninstalling the dotfiles using `install/install.sh`.

> **Testing status:** Tested in isolated temporary `$HOME` environments. Clean VM installations on **Fedora 45** (primary target), **Fedora 44** (secondary target), and **Arch Linux** (compatible) are scheduled for Phase 9.

---

## 1. Prerequisites

* **Git** and **GNU Stow** (`stow`)
* A **Wayland-capable** GPU/session (AMD, Intel, or NVIDIA with proprietary drivers loaded)
* Recommended: **Nerd Fonts** (`JetBrainsMono Nerd Font`, `FantasqueSansM Nerd Font`) — missing fonts do not prevent startup, but icons require them.

---

## 2. Clone the Repository

```bash
git clone https://github.com/xdeccx/XdeccX-Dots.git ~/dotfiles
cd ~/dotfiles
```

---

## 3. Choose a Profile

* **Minimal (`--profile minimal` or `--core`):** `hypr`, `waybar`, `wallust`, `kitty`, `rofi`, `swaync`, `wlogout`, `theming`, `zsh`
* **Complete (`--profile complete`, default):** All Minimal packages + `quickshell`, `cava`, `glava`, `fastfetch`, `btop`
* **Custom (`--profile custom --modules a,b,c`):** Pick exact Stow packages

```bash
# Dry-run first to inspect detected hardware, packages, and file conflicts
./install/install.sh --dry-run --profile complete --install-packages
```

---

## 4. Authorizing External Repositories (COPR / AUR)

Packages not present in official Fedora or Arch repositories (`quickshell`, `wallust`, `awww`, `wlogout`) are listed under `[copr]` in `install/packages/fedora.txt` and `[aur]` in `install/packages/arch.txt`.

* The installer **never** enables COPRs or installs AUR helpers silently.
* To allow the installer to prompt you for explicit authorization on Fedora:

```bash
./install/install.sh --profile complete --install-packages --allow-third-party
```

* On **Arch Linux**, install official packages via `pacman` and install AUR packages (`quickshell-git`, `wallust`, `awww`, `wlogout`) manually with your preferred AUR helper (`yay`/`paru`).

---

## 5. Conflict Resolution, Backups & Rollback

Before creating any symlinks:
1. `install.sh` simulates Stow conflicts (`stow -n -v` + path scan) and prints every existing file that would collide.
2. `--adopt` is **never** used automatically.
3. After your confirmation, conflicting files are moved to `~/.local/state/dotfiles-backups/<timestamp>/files/` and recorded in `manifest.tsv`.
4. If interrupted (`Ctrl+C` or error), a `trap` automatically rolls back from `manifest.tsv`.

To manually roll back to the latest backup:

```bash
./install/install.sh --rollback
```

---

## 6. Updating & Uninstalling

```bash
# Pull latest changes and restow (never overwrites local monitors.conf, 01-UserDefaults.conf, dock-config, qt5ct/qt6ct)
./install/install.sh --update

# Verify installation health
./install/install.sh --healthcheck

# Remove symlinks and optionally restore backed-up personal files
./install/install.sh --uninstall
```

---

## 7. CLI Reference (`install/install.sh`)

| Flag | Description |
| :--- | :--- |
| `--install` | Install selected packages (default) |
| `--update` | `git pull --ff-only` and restow packages |
| `--uninstall` | Unstow packages and optionally restore latest backup |
| `--rollback` | Restore latest backup from `manifest.tsv` |
| `--healthcheck` | Verify essential files, fallbacks, and symlinks |
| `--profile <minimal\|complete\|custom>` | Select installation profile |
| `--core` | Alias for `--profile minimal` |
| `--modules <a,b,c>` | Comma-separated Stow packages (with `--profile custom`) |
| `--target <dir>` | Custom target `$HOME` directory |
| `--dry-run` | Simulate packages and conflicts without modifying files |
| `--install-packages` | Check and offer to install missing distro packages |
| `--allow-third-party` | Allow prompting for COPR/AUR repositories |
| `--fallback-linker` | Symlink fallback when `stow` is absent (for isolated tests) |
| `--yes` | Non-interactive confirmation for backups/linking |
