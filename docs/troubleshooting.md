# Troubleshooting

## 1. Waybar crashes or disappears during refresh
* **Cause:** In Waybar `0.13`, multiple instances (`dock`, `main`, `clock`) share the same D-Bus GApplication ID (`fr.arouillard.waybar`). Launching or killing them in parallel can trigger a `SIGABRT`.
* **Fix:** Always use `~/.config/hypr/scripts/Refresh.sh` (or `Refresh.sh --light`), which uses a directory lock and launches/stops `dock → main → clock` sequentially.

## 2. GLava does not start or crashes (`SIGSEGV`)
* **Cause:** GLava is an X11/XWayland application and requires `DISPLAY` and an active XWayland server.
* **Fix:** Ensure `xorg-x11-server-Xwayland` (`xorg-xwayland` on Arch) is installed and `glava-watcher.service` is running:
  ```bash
  systemctl --user status glava-watcher.service
  ```
  If you prefer a pure-Wayland session without XWayland, uninstall the `glava` module (`--modules` without `glava`).

## 3. NVIDIA black screen or flickering
* **Cause:** NVIDIA environment variables were either missing (with proprietary driver) or injected without the driver loaded.
* **Fix:** Verify `nvidia-smi` works, then check `~/.config/hypr/UserConfigs/ENVariables.conf` against `templates/hypr/UserConfigs/ENVariables.nvidia.conf.example`.

## 4. Missing icons / boxes in Waybar, Kitty, or Rofi
* **Cause:** Nerd Fonts (`JetBrainsMono Nerd Font`, `FantasqueSansM Nerd Font`) are not installed.
* **Fix:** Install both fonts from [nerdfonts.com](https://www.nerdfonts.com/font-downloads) into `~/.local/share/fonts/` and run `fc-cache -fv`.

## 5. Wallust colors did not update in Kitty
* **Fix:** Ensure `~/.config/kitty/kitty.conf` includes `./kitty-themes/01-Wallust.conf` and has no hardcoded `foreground`/`background` overrides at the bottom. Open a new Kitty window or reload config (`Ctrl+Shift+F5`).

## 6. Restoring your previous setup
```bash
./install/install.sh --rollback
```
Backups and `manifest.tsv` are stored in `~/.local/state/dotfiles-backups/<timestamp>/`.
