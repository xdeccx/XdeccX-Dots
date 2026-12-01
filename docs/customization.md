# Customization Guide

This repository separates **shared** Stow-managed files from **local** per-machine files. Running `./install/install.sh --update` updates shared symlinks without touching your local overrides.

---

## 1. Local Files (Safe from Updates)

| File | Purpose | Template Source |
| :--- | :--- | :--- |
| `~/.config/hypr/monitors.conf` | Monitor resolutions, refresh rates, scales | `templates/hypr/monitors.conf.example` |
| `~/.config/hypr/UserConfigs/01-UserDefaults.conf` | `$term`, `$files`, `$browser`, `$editor` | `templates/hypr/UserConfigs/01-UserDefaults.conf.example` |
| `~/.config/hypr/UserConfigs/UserSettings.conf` | Keyboard layout (`kb_layout`), sensitivity, gaps | `stow/hypr/.../UserSettings.conf` |
| `~/.config/hypr/UserConfigs/UserKeybinds.conf` | Personal keybind additions/overrides | `stow/hypr/.../UserKeybinds.conf` |
| `~/.config/hypr/UserConfigs/ENVariables.conf` | GPU / scaling environment overrides | `templates/hypr/UserConfigs/ENVariables.nvidia.conf.example` |
| `~/.config/waybar/dock-config` | Pinned applications in the bottom dock | Generated dynamically on install |
| `~/.config/qt5ct/qt5ct.conf` & `qt6ct.conf` | Qt5/Qt6 color schemes and window state | `templates/theming/qt{5,6}ct.conf.example` |

---

## 2. Monitors & HiDPI Scaling

Default `monitors.conf` uses `monitor=,preferred,auto,auto`. To configure multiple monitors or scaling:
* Use **`nwg-displays`** (if installed), or edit `~/.config/hypr/monitors.conf` directly.
* For fractional/HiDPI scaling with XWayland apps, adjust `GDK_SCALE` and `QT_SCALE_FACTOR` in `~/.config/hypr/UserConfigs/ENVariables.conf`.

---

## 3. Swapping Default Applications

Edit `~/.config/hypr/UserConfigs/01-UserDefaults.conf`:

```ini
$term = kitty
$files = thunar
$browser = firefox "https://"
$editor = code
```

---

## 4. Customizing Waybar, Dock & Quickshell

* **Waybar style/layout:** Use `SUPER + CTRL + B` (styles) or `SUPER + ALT + B` (layouts), or edit `dock-config`.
* **Couple widget image:** Replace `~/.config/quickshell/couple/foto.png` with your own image (never committed to git if you keep it outside the repo or gitignored).
* **Fastfetch avatar:** Replace `~/.config/fastfetch/avatar.png` and run `~/.config/fastfetch/update_borda.sh`.
* **Optional Qylock:** If you install Qylock via `install/lib/optional_modules.sh`, override `SUPER + L` in `UserConfigs/UserKeybinds.conf`.

---

## 5. Workspace 10 Dashboard

The WS10 dashboard lives at `~/.config/quickshell/ws10-dashboard/` and opens on workspace 10 (`SUPER + 0`). `Refresh.sh` starts it, and `WindowRules.conf` hides the clock, couple widget, and Waylandar on that workspace.

### Configuration file

Edit `~/.config/quickshell/ws10-dashboard/data/config.json`. Every visible card is driven by this file; no project names, services, paths, or IPs are hardcoded in QML.

| Key | Purpose |
| :--- | :--- |
| `weather` | `card_title`, `city`, `lat`, `lon`, `timezone` for Open-Meteo. |
| `agenda` | `card_title`, `subtitle`; events come from `data/agenda.json`. |
| `cards` | Titles for the lab, projects, logs, and toggles cards. |
| `projects[]` | `key`, `name`, `path`, `action_label`, `fallback_meta`, `action_type`. |
| `services` | `tailscale`, `node`, `web`, `process`, `ollama`, and `wol` blocks. |
| `logs` | `units` (systemd user units), `repos` (git repositories), `files`. |
| `commands` | `editor`, `terminal`, `projects_root`, `gamemode_script`, `screenshot_script`, `wifi_restart`, `godot`. |
| `toggles[]` | `label`, `icon`, `action`, plus `service` or `state` when required. |

Supported project `action_type` values: `web`, `command`, `terminal`, `godot`, `logs`.

Supported toggle `action` values: `toggle_gamemode`, `restart_service`, `ssh`, `restart_wifi`, `screenshot`, `toggle_noise_suppress`.

### Minimal example

```json
{
  "weather": {
    "card_title": "LONDON - ENVIRONMENT",
    "city": "London",
    "lat": 38.7223,
    "lon": -9.1393,
    "timezone": "Europe/London"
  },
  "agenda": {
    "card_title": "AGENDA & DELIVERABLES",
    "subtitle": "University / Work"
  },
  "projects": [
    {
      "key": "my_app",
      "name": "My App",
      "path": "~/Projects/my-app",
      "action_label": "Open Web",
      "fallback_meta": "web • local",
      "action_type": "web",
      "url": "http://127.0.0.1:3000"
    }
  ],
  "services": {
    "web": {
      "label": "My App",
      "host": "127.0.0.1",
      "port": 3000,
      "systemd_user": ""
    }
  },
  "logs": {
    "units": ["my-app.service"],
    "repos": ["~/Projects/my-app"],
    "files": []
  },
  "commands": {
    "editor": "zed",
    "terminal": "kitty",
    "projects_root": "~/Projects"
  }
}
```

### Local layout override

`Refresh.sh` starts `$WS10_DASHBOARD_DIR/src` when `WS10_DASHBOARD_DIR` is set, otherwise `~/.config/quickshell/ws10-dashboard/src`. Set `WS10_DASHBOARD_DIR` to a private dashboard copy if you do not want your machine-specific values inside the shared repository.

The expected Quickshell namespace is `quickshell:ws10-dashboard`. If you rename it, update the three `layerrule` entries in `~/.config/hypr/UserConfigs/WindowRules.conf`.

### Agenda and todos

* `data/agenda.json`: list of `subject`, `title`, `priority`, `due_date`.
* `data/todos.json`: list of `id`, `text`, `done`, `created_at`.
