# Provenance & Licensing Inventory

This repository is licensed under **GNU GPL-3.0** (`LICENSE`), respecting the upstream licenses of the projects it builds upon. Third-party assets and optional external integrations retain their own original licenses.

| Component | Original Author / Maintainer | Source Repository | Upstream License | Modifications Made |
| :--- | :--- | :--- | :--- | :--- |
| **Base Hyprland / Waybar / Rofi / SwayNC / Wallust / Wlogout / Kitty / Scripts** | JaKooLit (archived Mar 2026; transferred to Dwilliams / LinuxBeginnings) | [`JaKooLit/Hyprland-Dots`](https://github.com/JaKooLit/Hyprland-Dots) / [`LinuxBeginnings/Hyprland-Dots`](https://github.com/LinuxBeginnings/Hyprland-Dots) & [`LinuxBeginnings/Fedora-Hyprland`](https://github.com/LinuxBeginnings/Fedora-Hyprland) | **GPL-3.0** | Reorganized into GNU Stow packages; added triple Waybar (`main` + `clock` overlay + `dock` with `waybar_auto_hide.py`), atomic Wallust staging (`WallustPublish.sh`), Waybar auto-contrast (`WaybarTextColor.sh`), `awww` native support, and `GlavaFullscreenWatcher.sh`. |
| **ThemeChanger.sh** | Ahum Maitra | [`TheAhumMaitra/cautious-waddle`](https://github.com/TheAhumMaitra/cautious-waddle) | **GPL-3.0-or-later** | Integrated atomic `WallustPublish.sh` staging step. |
| **Quickshell `couple` & `modern-clock`** | `xdeccx` (with bundled open-source fonts in `modern-clock/Widget/`) | Original local modules | **GPL-3.0** (fonts retain their individual licenses) | Replaced personal photo with neutral placeholder; adapting hardcoded paths to `Quickshell.env("HOME")`. |
| **Quickshell `overview`** | end-4 / Quickshell community adaptations | Local Quickshell module | Check upstream QML headers before redistribution | Kept only active `overview/` module; excluded unused duplicates. |
| **GLava (`glava-watcher.service`)** | GLava upstream + `xdeccx` watcher scripts | Local XWayland audio visualizer config | **GPL-3.0** | Added `GlavaFullscreenWatcher.sh`, `GlavaPlace.py`, and systemd user unit with `DISPLAY` derivation. |
| **Fastfetch (`update_borda.sh`)** | `xdeccx` | Local config & ImageMagick border script | **GPL-3.0** | Replaced personal avatar with neutral placeholder; adapting paths to `$HOME`. |
| **Waylandar (Optional External)** | `samjoshuadud` | [`samjoshuadud/waylandar`](https://github.com/samjoshuadud/waylandar) (pinned commit `e7ce830`) | **MIT** | Not bundled in this repo; optionally cloned/uninstalled independently by `install.sh`. |
| **Qylock (Optional External)** | `Darkkal44` | [`Darkkal44/qylock`](https://github.com/Darkkal44/qylock) (commit `5193107`) | **GPL-3.0** (verified in `5193107:LICENSE`) | Not bundled in this repo; `hyprlock` is the default lockscreen, `qylock` is optional. |
