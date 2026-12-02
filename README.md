<div align="center">

<img src="assets/logo_dots.png" alt="Xdeccx Dots Logo" width="100%" />

# Xdeccx Dots

**A dark, adaptive Wayland desktop built on Hyprland, triple-bar Waybar, Quickshell, and atomic Wallust dynamic theming.**

[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![Compositor: Hyprland](https://img.shields.io/badge/Hyprland-0.55%2B-76C79D.svg)](https://hyprland.org/)
[![Primary Target: Fedora 45 / 44](https://img.shields.io/badge/Target-Fedora%2045%20%2F%2044-51A2DA.svg)](docs/installation.md)
[![Arch Linux: Compatible (Untested)](https://img.shields.io/badge/Arch%20Linux-Compatible%20(Untested)-1793D1.svg)](docs/installation.md)
[![Contact: Email](https://img.shields.io/badge/Contact-Email-EA4335.svg)](mailto:joaosantosleite@gmail.com)

*English documentation — [Installation Guide](docs/installation.md) · [Dependencies](docs/dependencies.md) · [Keybinds](docs/keybinds.md) · [Dynamic Theming](docs/dynamic-theming.md) · [Customization](docs/customization.md) · [Troubleshooting](docs/troubleshooting.md) · [Screenshots Manifest](docs/screenshots.md)*

<br/>

![Xdeccx Dots desktop](assets/screenshots/desktop/main-empty.png)

</div>

> [!NOTE]
> This project is under active evolution. Bugs or unexpected behavior may appear on different hardware or distributions. Run `./install/install.sh --dry-run --profile complete` first.

---

## Table of Contents

- [Overview](#overview)
- [Screenshots](#screenshots)
- [Features & Architecture](#features--architecture)
- [Supported Distributions & Hardware](#supported-distributions--hardware)
- [Installation Profiles](#installation-profiles)
- [Quick Start](#quick-start)
- [Selective Installation](#selective-installation)
- [Dynamic Theming & Wallpapers](#dynamic-theming--wallpapers)
- [Workspace 10 Dashboard](#workspace-10-dashboard)
- [Optional Wallpaper Pack](#optional-wallpaper-pack)
- [Keybinds Overview](#keybinds-overview)
- [Updating, Backup, Rollback & Uninstall](#updating-backup-rollback--uninstall)
- [Troubleshooting](#troubleshooting)
- [Bugs, Feedback & Contact](#bugs-feedback--contact)
- [Credits, Usage & License](#credits-usage--license)

---

## Overview

This repository packages a modular Hyprland desktop environment designed to preserve a dark, translucent, wallpaper-adaptive aesthetic without hardcoding user paths, monitor outputs, or machine-specific hardware. It includes a configurable Quickshell **Workspace 10 dashboard** with real system metrics, projects, services, agenda, logs, and media controls.

Shared configurations are managed via **GNU Stow** (`stow/`), while machine-local files (`monitors.conf`, `01-UserDefaults.conf`, `dock-config`, `qt5ct.conf`, `qt6ct.conf`) are materialized from `templates/` on first install and never overwritten during updates.

---

## Screenshots

### Multi-Window Workflow & Dynamic Wallust Palettes

| Tiled Workflow (Fastfetch Logo + Btop + GLava)                  | Wallust Dynamic Palette Showcase (6 Real Wallpapers)                    |
|:---------------------------------------------------------------:|:-----------------------------------------------------------------------:|
| ![Tiled Workflow](assets/screenshots/desktop/main-workflow.png) | ![Palette Showcase](assets/screenshots/wallpapers/palette-showcase.png) |

### Audio Visualizers (MPRIS + GLava) & Quickshell

| GLava Live Audio Visualizer (MPRIS)                       | Quickshell Overview (`SUPER + A`)                                  |
|:---------------------------------------------------------:|:------------------------------------------------------------------:|
| ![GLava Live](assets/screenshots/features/glava-live.gif) | ![Quickshell Overview](assets/screenshots/quickshell/overview.png) |

### Workspace 10 Dashboard (WS10)

A full-screen Quickshell surface on Hyprland workspace 10. It is shown only on workspace 10, polls local metrics only while visible, hides the clock, couple widget, and Waylandar on that workspace, and reads every card from `~/.config/quickshell/ws10-dashboard/data/config.json`.

[![WS10 Dashboard](assets/screenshots/features/ws10-dashboard.gif)](assets/screenshots/features/ws10-dashboard.mp4)

[Watch the WS10 MP4](assets/screenshots/features/ws10-dashboard.mp4) · [Watch WS9 Clean Desktop + Live GLava (MP4)](assets/screenshots/features/ws9-workspace.mp4) · Configuration: [Customization Guide](docs/customization.md#5-workspace-10-dashboard)

### Terminal & Menus

| Kitty + Fastfetch (Official Logo)                                            | Rofi Launcher (`SUPER + D`)                                     | Rofi Wallpaper Picker (`SUPER + W`)                               |
|:----------------------------------------------------------------------------:|:---------------------------------------------------------------:|:-----------------------------------------------------------------:|
| ![Kitty and Fastfetch](assets/screenshots/terminal/kitty-fastfetch-cava.png) | ![Rofi Launcher](assets/screenshots/features/rofi-launcher.png) | ![Rofi Wallpaper](assets/screenshots/features/rofi-wallpaper.png) |

| Rofi Clipboard (`SUPER + ALT + V`)                                | SwayNC Panel (`SUPER + SHIFT + N`)                            | Wlogout Menu (`CTRL + ALT + P`)                               |
|:-----------------------------------------------------------------:|:-------------------------------------------------------------:|:-------------------------------------------------------------:|
| ![Rofi Clipboard](assets/screenshots/features/rofi-clipboard.png) | ![SwayNC Panel](assets/screenshots/features/swaync-panel.png) | ![Wlogout Menu](assets/screenshots/features/wlogout-menu.png) |

### Waybar

![Waybar Topbar](assets/screenshots/waybar/topbar-full.png)

### Full Desktop Preview (Personal Setup)

[Watch the full desktop preview (MP4)](assets/screenshots/desktop/preview.mp4)

> [!NOTE]
> This preview was recorded on the author's personalized machine. The couple widget and the command-line (terminal) photo contain personal images of the author and his girlfriend. You can replace them with any images you like.

Full capture inventory: [docs/screenshots.md](docs/screenshots.md).

---

## Features & Architecture

| Layer                    | Tooling                      | Role                                                                                                                    |
|:------------------------ |:---------------------------- |:----------------------------------------------------------------------------------------------------------------------- |
| **Compositor**           | Hyprland (`0.55.2` audited)  | Tiling/floating WM, animations, blur, dynamic borders, lid-switch handling                                              |
| **Topbar & Dock**        | Waybar (`v0.13.0` audited)   | Sequential triple-instance setup (`main` bar + `clock` overlay + auto-hiding `dock` via `waybar_auto_hide.py`)          |
| **Desktop Widgets**      | Quickshell (`0.3.0` audited) | `overview` (`SUPER + A`), `modern-clock`, `couple` widget, `WS10` dashboard, plus optional `Waylandar`                  |
| **Dynamic Colors**       | Wallust (`3.5.2` audited)    | Atomic staging (`~/.cache/wallust-stage` → `WallustPublish.sh`) + Waybar luminance auto-contrast (`WaybarTextColor.sh`) |
| **Wallpapers**           | `awww` (ex-`swww`)           | Smooth wallpaper transitions & XDG-aware selector (`WallpaperSelect.sh` / `WallpaperRandom.sh`)                         |
| **Audio Visualizers**    | CAVA & GLava                 | Waybar/terminal spectrum (`cava`) + fullscreen-aware desktop visualizer (`glava-watcher.service`, optional)             |
| **Launcher & Menus**     | Rofi (Wayland) & Wlogout     | App launcher, clipboard (`cliphist`), emoji picker (`emoji-data.txt`), calculator, power menu                           |
| **Notifications & Lock** | SwayNC, Hyprlock, Hypridle   | Notification center, default lockscreen (`SUPER + L`), idle management                                                  |
| **Terminal & Shell**     | Kitty, Zsh, Fastfetch, Btop  | Wallust-themed Kitty (`01-Wallust.conf`), dynamic-border Fastfetch avatar, clean `.zshrc`                               |

---

## Supported Distributions & Hardware

| Target                | Status                            | Notes                                                                                                                    |
|:--------------------- |:--------------------------------- |:------------------------------------------------------------------------------------------------------------------------ |
| **Fedora 45**         | **Primary test target**           | Official repos + optional COPR (`errornointernet/quickshell`, `solopasha/hyprland`)                                      |
| **Fedora 44**         | **Secondary test target**         | Supported release; same package workflow as Fedora 45                                                                    |
| **Fedora 42**         | *Historical audit reference only* | Original audited machine (End of Life as of May 2026)                                                                    |
| **Arch Linux**        | **Compatible (Untested)**         | Package manifest provided (`install/packages/arch.txt`); requires AUR for `quickshell-git`, `wallust`, `awww`, `wlogout` |
| **openSUSE / Ubuntu** | *Partially compatible (Untested)* | Manual package installation required                                                                                     |
| **Debian Stable**     | *Not supported*                   | Package versions too old for Hyprland `0.53+` syntax and Quickshell                                                      |

* **Hardware compatibility:** Tested on AMD Radeon iGPU laptop. Intel iGPU, NVIDIA (driver-verified injection), multi-monitor setups, and custom XDG directories are **simulated in isolated `$HOME` tests** and still require physical/VM validation.

---

## Installation Profiles

| Profile                  | Flag                               | Included Stow Packages                                                              |
|:------------------------ |:---------------------------------- |:----------------------------------------------------------------------------------- |
| **Minimal**              | `--profile minimal` (or `--core`)  | `hypr`, `waybar`, `wallust`, `kitty`, `rofi`, `swaync`, `wlogout`, `theming`, `zsh` |
| **Complete** *(default)* | `--profile complete`               | All **Minimal** packages + `quickshell`, `cava`, `glava`, `fastfetch`, `btop`       |
| **Custom**               | `--profile custom --modules a,b,c` | User-selected list of Stow packages                                                 |

Optional external integrations (**Waylandar**, **Qylock**) are independent and never required. See [docs/dependencies.md](docs/dependencies.md) for the full package breakdown.

---

## Quick Start

```bash
git clone https://github.com/xdeccx/XdeccX-Dots.git ~/dotfiles
cd ~/dotfiles

# 1. Dry-run conflict simulation (safe, makes no changes)
./install/install.sh --dry-run --profile complete

# 2. Install dotfiles (prompts before backing up conflicts or enabling third-party repos)
./install/install.sh --profile complete --install-packages
```

> [!IMPORTANT]
> **Third-party repositories:** COPR (Fedora) and AUR (Arch) are **never** enabled automatically. Pass `--allow-third-party` if you want the installer to prompt for explicit authorization, or install `quickshell`, `wallust`, `awww`, and `wlogout` manually.

> [!TIP]
> **Workspace 10:** after installation, switch to workspace 10 (`SUPER + 0`) to open the dashboard. Configure it in `~/.config/quickshell/ws10-dashboard/data/config.json`.

---

## Selective Installation

```bash
# Minimal desktop only (no Quickshell, GLava, CAVA, Fastfetch, Btop)
./install/install.sh --profile minimal

# Custom module selection
./install/install.sh --profile custom --modules hypr,waybar,wallust,kitty,rofi,swaync,zsh
```

---

## Dynamic Theming & Wallpapers

When you pick a wallpaper (`SUPER + W` or `CTRL + ALT + W`), `awww` applies the image and triggers `WallustSwww.sh`:

1. `wallust run -s` writes templates to `~/.cache/wallust-stage/` (preventing half-written reads).
2. `WaybarTextColor.sh` measures wallpaper luminance and writes `@bar_text` (`#ffffff` or `#1a1a1e`) atomically.
3. `WallustPublish.sh` atomically moves staged files to Hyprland, Waybar, Quickshell (`qml_color.json`), Rofi, Kitty (`01-Wallust.conf`), CAVA, and GLava.
4. `Refresh.sh --light` reloads components cleanly.

Pre-populated fallback palettes are included so a fresh install boots cleanly before selecting a wallpaper. Details in [docs/dynamic-theming.md](docs/dynamic-theming.md).

### Pipeline Performance (Measured on AMD Ryzen 7 PRO 5850U)

| Stage                         | Before                                 | After Optimization                                   |
|:----------------------------- |:--------------------------------------:|:----------------------------------------------------:|
| `awww img` + `WallustSwww.sh` | ~180 ms *(+5000 ms on cache-hit wait)* | **554 ms** (parallel + live `SIGUSR1` to Kitty/CAVA) |
| `Refresh.sh --light`          | 4694 ms                                | **1595 ms** (0.05s polling + async Fastfetch border) |
| **Total Global Refresh**      | **~4.96 s (up to ~10 s)**              | **2.15 s**                                           |

---

## Workspace 10 Dashboard

Switch to workspace 10 (`SUPER + 0`) to open a full-screen Quickshell dashboard. `Refresh.sh` starts it, and it polls local metrics only while workspace 10 is visible. The clock, couple widget, and Waylandar hide automatically on that workspace.

- **Homelab & Projects:** service status monitors, Wake-on-LAN trigger, configurable project shortcuts, and recent system logs.
- **Performance & Scratchpad:** live CPU sparkline, RAM/GPU/VRAM/Disk meters, local Ollama status, and persistent quick-note TODO list.
- **Agenda & Focus:** interactive monthly calendar, priority-tagged tasks/deadlines, and built-in Pomodoro timer.
- **Environment & Controls:** Open-Meteo local weather + 3-day forecast, MPRIS media & PipeWire audio matrix, and quick automation toggles.

Everything is configured in `~/.config/quickshell/ws10-dashboard/data/config.json`: weather location, agenda, project shortcuts, local services, log sources, command paths, and quick toggles. See [docs/customization.md](docs/customization.md#5-workspace-10-dashboard).

---

## Optional Wallpaper Pack

Due to its size (**176 images, ~820 MB**) and third-party image origins, the full wallpaper collection is **not** stored inside the Git repository.

During `./install/install.sh`, you are interactively asked whether you want to download the pack into `$XDG_PICTURES_DIR/wallpapers` (without overwriting existing wallpapers), or you can trigger it independently at any time:

```bash
# Download and extract the optional wallpaper pack (with progress logs & SHA-256 check)
./install/install.sh --wallpapers

# Package local wallpapers into a .tar.zst archive for GitHub Releases
./install/scripts/package-wallpapers.sh
```

---

## Keybinds Overview

| Keybind                               | Action                                             |
|:------------------------------------- |:-------------------------------------------------- |
| `SUPER + Return`                      | Open terminal (`$term`, default Kitty)             |
| `SUPER + D`                           | Application launcher (`rofi`)                      |
| `SUPER + A`                           | Quickshell desktop overview                        |
| `SUPER + 0`                           | Workspace 10 dashboard                             |
| `SUPER + SHIFT + G`                   | Toggle Game Mode                                   |
| `SUPER + W` / `CTRL + ALT + W`        | Select wallpaper / Random wallpaper                |
| `SUPER + T`                           | Global Wallust theme switcher                      |
| `SUPER + L`                           | Lock screen (`hyprlock` by default)                |
| `SUPER + SHIFT + N`                   | Toggle SwayNC notification panel                   |
| `SUPER + Print` / `SUPER + SHIFT + S` | Fullscreen screenshot / Area annotation (`swappy`) |
| `SUPER + SHIFT + R`                   | Toggle area screen recording (`wf-recorder`)       |
| `CTRL + ALT + P`                      | Power menu (`wlogout`)                             |

Full reference: [docs/keybinds.md](docs/keybinds.md).

---

## Updating, Backup, Rollback & Uninstall

```bash
# Update repository and restow shared packages (preserves local templates/configs)
./install/install.sh --update

# Verify installation health
./install/install.sh --healthcheck

# Rollback to the latest pre-install backup manifest
./install/install.sh --rollback

# Uninstall Stow symlinks and optionally restore previous files
./install/install.sh --uninstall
```

---

## Troubleshooting

See [docs/troubleshooting.md](docs/troubleshooting.md) for common fixes (Waybar D-Bus sequencing, GLava XWayland `DISPLAY`, NVIDIA drivers, and Nerd Fonts).

---

## Bugs, Feedback & Contact

This project is under active development and may contain bugs or edge cases, especially outside the primary Fedora/AMD test machine. If you find a bug, have a suggestion, or need help, open a [GitHub Issue](https://github.com/xdeccx/XdeccX-Dots/issues) or email [joaosantosleite@gmail.com](mailto:joaosantosleite@gmail.com).

---

## Credits, Usage & License

You are free to use, modify, adapt, and share these dotfiles, including forks, videos, showcases, and derivative rices. If you publish or showcase a fork or derivative work, please credit **xdeccx** with a link to this repository: [github.com/xdeccx/XdeccX-Dots](https://github.com/xdeccx/XdeccX-Dots).

* Licensed under **GNU General Public License v3.0** ([LICENSE](LICENSE)).
* Built upon the foundation of [`JaKooLit/Hyprland-Dots`](https://github.com/JaKooLit/Hyprland-Dots) and [`JaKooLit/Fedora-Hyprland`](https://github.com/JaKooLit/Fedora-Hyprland) (archived March 2026, now maintained at [`LinuxBeginnings`](https://github.com/LinuxBeginnings)).
* Full component provenance and third-party license details: [PROVENANCE.md](PROVENANCE.md).
