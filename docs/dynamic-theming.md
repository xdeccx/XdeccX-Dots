# Dynamic Theming Architecture

This setup preserves a dark, modern aesthetic while adapting accent colors and text contrast to any wallpaper.

---

## 1. End-to-End Pipeline

```text
Wallpaper selected (SUPER + W / CTRL + ALT + W)
  │
  ▼
awww img <wallpaper>
  │
  ▼
WallustSwww.sh
  ├──► wallust run -s <wallpaper>  ──► ~/.cache/wallust-stage/*
  ├──► WaybarTextColor.sh          ──► ~/.config/waybar/wallust/colors-text.css (atomic mv)
  └──► WallustPublish.sh           ──► atomic mv stage -> live targets:
         ├── ~/.config/hypr/wallust/wallust-hyprland.conf
         ├── ~/.config/waybar/wallust/colors-waybar.css
         ├── ~/.config/quickshell/qml_color.json
         ├── ~/.config/rofi/wallust/colors-rofi.rasi
         ├── ~/.config/kitty/kitty-themes/01-Wallust.conf
         ├── ~/.config/cava/config
         └── ~/.config/glava/bars.glsl
  │
  ▼
Refresh.sh --light (restarts Waybar bars sequentially, updates Fastfetch border, signals GLava watcher)
```

---

## 2. Why Atomic Staging Matters

Wallust writes template files incrementally. Reading a CSS or GLSL file mid-write previously caused crashes in Waybar and GLava. Writing to `~/.cache/wallust-stage/` first and publishing via `mv -f` (`WallustPublish.sh`) guarantees consumers only ever see complete files.

---

## 3. Waybar Auto-Contrast (`WaybarTextColor.sh`)

Wallust's `harddark` palette keeps dark backgrounds, which is great for terminals and borders, but a transparent topbar over a bright wallpaper needs dark text to stay readable. `WaybarTextColor.sh` samples a 64×64 thumbnail with Pillow:
* **Luminance < 0.55:** White text (`#ffffff`) and subtle translucent pills.
* **Luminance ≥ 0.55:** Dark text (`#1a1a1e`) and slightly higher pill opacity.

---

## 4. Quickshell & Kitty Integration

* **Quickshell (`couple`):** Uses `FileView` with `watchChanges: true` on `XDG_CONFIG_HOME/quickshell/qml_color.json` to animate border and particle colors smoothly.
* **Kitty:** `kitty.conf` includes `./kitty-themes/01-Wallust.conf` without hardcoded overrides at the bottom, so terminal colors match the wallpaper palette.
* **First-boot fallbacks:** All 8 Wallust target files are pre-populated in `stow/` so a brand-new installation works before any wallpaper is chosen.
