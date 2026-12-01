# Keybinds Reference

Default modifier: `$mainMod = SUPER` (defined in `stow/hypr/.config/hypr/configs/Keybinds.conf`).  
Add personal overrides in `~/.config/hypr/UserConfigs/UserKeybinds.conf` so updates never overwrite them.

---

## Core & Applications

| Keybind | Action |
| :--- | :--- |
| `SUPER + Return` | Open terminal (`$term`) |
| `SUPER + SHIFT + Return` | Dropdown terminal (`Dropterminal.sh`) |
| `SUPER + D` | Application launcher (`rofi`) |
| `SUPER + B` | Open browser (`$browser`) |
| `SUPER + E` | Open file manager (`$files`) |
| `SUPER + Z` | Open code editor (`$editor`) |
| `SUPER + A` | Toggle Quickshell desktop overview |
| `SUPER + C` | Toggle Waylandar dashboard *(if installed)* |

## Wallpapers & Visuals

| Keybind | Action |
| :--- | :--- |
| `SUPER + W` | Wallpaper selector (`WallpaperSelect.sh`) |
| `CTRL + ALT + W` | Random wallpaper (`WallpaperRandom.sh`) |
| `SUPER + SHIFT + W` | Wallpaper effects (`WallpaperEffects.sh`) |
| `SUPER + T` | Global Wallust theme switcher (`ThemeChanger.sh`) |
| `SUPER + ALT + R` | Refresh Waybar, dock, SwayNC, Quickshell, GLava (`Refresh.sh`) |
| `SUPER + SHIFT + A` | Hyprland animations menu |
| `SUPER + N` | Toggle night light (`Hyprsunset.sh`) |
| `SUPER + ALT + O` | Toggle blur |
| `SUPER + SHIFT + G` | Toggle Game Mode |

## Window & Workspace Management

| Keybind | Action |
| :--- | :--- |
| `SUPER + Q` | Close active window |
| `SUPER + SHIFT + Q` | Kill active process |
| `SUPER + SPACE` | Toggle floating |
| `SUPER + SHIFT + F` / `CTRL + F` | Fullscreen / Maximize |
| `SUPER + 1..0` | Switch to workspace 1–10 |
| `SUPER + 0` | Open workspace 10 (WS10 dashboard) |
| `SUPER + SHIFT + 1..0` | Move active window to workspace 1–10 |
| `SUPER + Arrow Keys` | Move focus |
| `SUPER + SHIFT + Arrow Keys` | Resize active window |
| `SUPER + CTRL + Arrow Keys` | Move window |

Workspace 10 hosts the WS10 dashboard. The clock, couple widget, and Waylandar hide there automatically.

## System, Menus & Media

| Keybind | Action |
| :--- | :--- |
| `SUPER + L` / `CTRL + ALT + L` | Lock screen (`LockScreen.sh` → `hyprlock`) |
| `CTRL + ALT + P` | Power menu (`wlogout`) |
| `SUPER + SHIFT + N` | Toggle SwayNC notification panel |
| `SUPER + SHIFT + E` | Quick settings menu (`Kool_Quick_Settings.sh`) |
| `SUPER + H` / `SUPER + SHIFT + K` | Keybind hints (`yad`) / Searchable keybinds (`rofi`) |
| `SUPER + ALT + V` | Clipboard manager (`cliphist` + `rofi`) |
| `SUPER + ALT + E` | Emoji picker (`RofiEmoji.sh`) |
| `SUPER + ALT + C` | Calculator (`RofiCalc.sh`) |
| `SUPER + Print` / `SUPER + SHIFT + S` | Screenshot now / Area annotation (`swappy`) |
| `SUPER + SHIFT + R` | Toggle area screen recording (`wf-recorder`) |
