#!/usr/bin/env bash
# Post-installation healthcheck

run_healthcheck() {
    local target_home="$1"
    local issues=0

    echo "=== Post-Install Healthcheck ($target_home) ==="

    # 1. Check essential files/fallbacks
    local required=(
        ".config/hypr/hyprland.conf"
        ".config/hypr/monitors.conf"
        ".config/hypr/UserConfigs/01-UserDefaults.conf"
        ".config/waybar/config"
        ".config/waybar/style.css"
        ".config/waybar/wallust/colors-waybar.css"
        ".config/waybar/wallust/colors-text.css"
        ".config/wallust/wallust.toml"
        ".config/kitty/kitty.conf"
        ".config/kitty/kitty-themes/01-Wallust.conf"
        ".zshrc"
    )
    if [ -d "$target_home/.config/quickshell" ]; then
        required+=(
            ".config/quickshell/qml_color.json"
            ".config/quickshell/ws10-dashboard/src/shell.qml"
            ".config/quickshell/ws10-dashboard/data/config.json"
            ".config/quickshell/ws10-dashboard/scripts/collect_metrics.py"
        )
    fi
    local rel
    for rel in "${required[@]}"; do
        if [ ! -e "$target_home/$rel" ]; then
            echo "[FAIL] Missing: $target_home/$rel"
            issues=$((issues + 1))
        fi
    done

    # 2. Check for broken symlinks inside .config
    if [ -d "$target_home/.config" ]; then
        while IFS= read -r -d '' link; do
            if [ ! -e "$link" ]; then
                # Ignore glava /usr/share/glava symlinks if glava is not installed
                if [[ "$link" == */glava/* ]] && ! command -v glava >/dev/null 2>&1; then
                    continue
                fi
                echo "[WARN] Broken symlink: $link -> $(readlink "$link")"
            fi
        done < <(find "$target_home/.config" -type l -print0)
    fi

    if [ "$issues" -eq 0 ]; then
        echo "[OK] Healthcheck passed with 0 critical issues."
        return 0
    fi
    echo "[FAIL] Healthcheck detected $issues critical issue(s)."
    return 1
}
