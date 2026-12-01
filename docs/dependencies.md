# Dependencies & Manifests

All package lists live in `install/packages/`:
* `install/packages/fedora.txt` (Fedora 44 / 45)
* `install/packages/arch.txt` (Arch Linux)
* `install/packages/optional.txt` (module-to-package mapping)

Shared dependencies across multiple modules are automatically deduplicated by `resolve_profile_packages()` in `install/lib/packages.sh`.

---

## 1. Mandatory Core (`[core]` — Minimal & Complete)

| Category | Packages (Fedora / Arch) | Used By |
| :--- | :--- | :--- |
| **Compositor & Portals** | `hyprland`, `xdg-desktop-portal`, `xdg-desktop-portal-hyprland`, `xdg-desktop-portal-gtk`, `xfce-polkit` / `hyprpolkitagent` | Hyprland session, file dialogs, privilege prompts |
| **Bar, Launcher & Notifications** | `waybar`, `rofi-wayland`, `swaync`, `libnotify`, `yad` | Topbar/clock/dock, app & emoji menus, notifications, `KeyHints.sh` |
| **Terminal & Shell** | `kitty`, `zsh`, `zsh-autosuggestions`, `zsh-syntax-highlighting`, `fzf`, `lsd` | Terminal, shell prompt & aliases |
| **Lock, Idle & Screen** | `hyprlock`, `hypridle`, `hyprpicker`, `hyprsunset`, `grim`, `slurp`, `swappy`, `wl-clipboard`, `cliphist` | Locking, night light, screenshots, clipboard history |
| **Audio, Network & Power** | `pipewire`, `wireplumber`, `pamixer`, `pavucontrol`, `playerctl`, `brightnessctl`, `network-manager-applet`, `NetworkManager-tui` / `networkmanager`, `blueman` | Volume/media keys, brightness, Wi-Fi/BT tray |
| **Scripting & Utilities** | `python3`, `python3-pillow`, `python3-requests`, `jq`, `bc`, `socat`, `curl`, `xdg-user-dirs`, `util-linux`, `procps-ng`, `psmisc`, `stow` | `WaybarTextColor.sh`, `Weather.py`, `waybar_auto_hide.py`, `Refresh.sh`, Stow |
| **Qt Theming** | `qt5ct`, `qt6ct`, `kvantum` | Consistent dark Qt5/Qt6 styling |

---

## 2. Complete Profile Additions (`[complete]`)

| Package (Fedora / Arch) | Purpose |
| :--- | :--- |
| `cava` | Audio spectrum in Waybar (`custom/cava_mviz`) and terminal |
| `fastfetch` | System summary on Zsh startup |
| `btop` | Resource monitor (`WaybarScripts.sh --btop`) |
| `ImageMagick` / `imagemagick` | `WallpaperEffects.sh` and `fastfetch/update_borda.sh` |
| `thunar` | Default file manager fallback |

---

## 3. External Repositories (`[copr]` / `[aur]`)

These tools are **required for full theming/widgets** but live outside official Fedora/Arch repositories:

| Tool | Fedora Source | Arch Source | Fallback if Absent |
| :--- | :--- | :--- | :--- |
| `wallust` | COPR `solopasha/hyprland` (or `cargo`) | AUR `wallust` (or `cargo`) | Static fallback palettes in `stow/` |
| `awww` | COPR `solopasha/hyprland` (or `cargo`) | AUR `awww` / `swww` | Static wallpaper via `swaybg`/`hyprpaper` |
| `quickshell` | COPR `errornointernet/quickshell` | AUR `quickshell-git` | Widgets skipped silently in `Refresh.sh` |
| `wlogout` | COPR `solopasha/hyprland` | AUR `wlogout` | Direct `systemctl`/`hyprctl` keybinds |

---

## 4. Optional Independent Modules (`[optional]`)

* `glava` + `xorg-x11-server-Xwayland` (`xorg-xwayland` on Arch): Background audio visualizer (`glava-watcher.service`).
* `wf-recorder`: Wayland area screen recording (`SUPER + SHIFT + R`).
* `nvtop`: GPU monitor (`WaybarScripts.sh --nvtop`).
* `nwg-displays`: GUI monitor layout editor.
* **Waylandar** (`samjoshuadud/waylandar`, MIT, pinned commit `e7ce830`) and **Qylock** (`Darkkal44/qylock`, GPL-3.0, pinned commit `5193107`): Managed independently by `install/lib/optional_modules.sh`.
* Waylandar receives `install/patches/waylandar-ws10-hidden.patch` after clone so it hides on workspace 10. The installer applies it once and skips it when the WS10 guard is already present.

---

## 5. Fonts & Cursors

* **Recommended fonts:** `JetBrainsMono Nerd Font`, `FantasqueSansM Nerd Font`, `Victor Mono` (for `hyprlock.conf`). `Doto-Variable.ttf` is bundled in `stow/quickshell/.config/quickshell/modern-clock/Widget/fonts/`.
* **Cursor:** `Bibata-Modern-Ice` (configured in `ENVariables.conf`).
* Missing fonts/cursors do **not** block startup; fallback system fonts/cursors are used until installed.
