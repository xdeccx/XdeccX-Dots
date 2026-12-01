#!/usr/bin/env bash
# GNU Stow conflict simulation, safe backup, linking, update, and uninstall

# Scans all target paths in $target_home for the given stow packages.
# Prints conflicting paths (files/dirs/foreign symlinks that already exist).
scan_stow_conflicts() {
    local stow_dir="$1"
    local target_home="$2"
    shift 2
    local pkg

    for pkg in "$@"; do
        local pkg_root="$stow_dir/$pkg"
        [ -d "$pkg_root" ] || continue
        while IFS= read -r -d '' src_file; do
            local rel="${src_file#"$pkg_root"/}"
            local dst="$target_home/$rel"
            if [ -e "$dst" ] || [ -L "$dst" ]; then
                if [ -L "$dst" ]; then
                    local resolved
                    resolved="$(readlink -f "$dst" 2>/dev/null || true)"
                    # Already linked to our repo? Not a conflict.
                    if [[ "$resolved" == "$pkg_root/"* ]]; then
                        continue
                    fi
                fi
                printf '%s\n' "$dst"
            fi
        done < <(find "$pkg_root" \( -type f -o -type l \) -print0)
    done | sort -u
}

simulate_stow_conflicts() {
    local stow_dir="$1"
    local target_home="$2"
    shift 2

    if command -v stow >/dev/null 2>&1; then
        stow -n -v -d "$stow_dir" -t "$target_home" "$@" 2>&1 || true
    fi
    scan_stow_conflicts "$stow_dir" "$target_home" "$@"
}

apply_stow_packages() {
    local stow_dir="$1"
    local target_home="$2"
    local use_fallback_linker="${3:-0}"
    shift 3
    local pkgs=("$@")

    # 1. Backup any pre-existing conflicts (never silently overwrite!)
    local conflict
    while IFS= read -r conflict; do
        [ -n "$conflict" ] || continue
        backup_target "$conflict" "$target_home"
    done < <(scan_stow_conflicts "$stow_dir" "$target_home" "${pkgs[@]}")

    # 2. Link packages
    if command -v stow >/dev/null 2>&1; then
        stow --restow -d "$stow_dir" -t "$target_home" "${pkgs[@]}"
        # Record stowed files in manifest for clean rollback
        local pkg src_file rel dst
        for pkg in "${pkgs[@]}"; do
            while IFS= read -r -d '' src_file; do
                rel="${src_file#"$stow_dir/$pkg"/}"
                dst="$target_home/$rel"
                record_manifest "SYMLINK" "$dst" ""
            done < <(find "$stow_dir/$pkg" \( -type f -o -type l \) -print0)
        done
    elif [ "$use_fallback_linker" -eq 1 ]; then
        # Isolated test fallback when gnu stow binary is not installed on host
        local pkg src_file rel dst
        for pkg in "${pkgs[@]}"; do
            while IFS= read -r -d '' src_file; do
                rel="${src_file#"$stow_dir/$pkg"/}"
                dst="$target_home/$rel"
                mkdir -p "$(dirname "$dst")"
                ln -snf "$src_file" "$dst"
                record_manifest "SYMLINK" "$dst" ""
            done < <(find "$stow_dir/$pkg" \( -type f -o -type l \) -print0)
        done
    else
        echo "ERROR: 'stow' is required. Install gnu stow or run with --dry-run." >&2
        return 1
    fi
}

unstow_packages() {
    local stow_dir="$1"
    local target_home="$2"
    local use_fallback_linker="${3:-0}"
    shift 3
    local pkgs=("$@")

    if command -v stow >/dev/null 2>&1; then
        stow -D -d "$stow_dir" -t "$target_home" "${pkgs[@]}" || true
    elif [ "$use_fallback_linker" -eq 1 ]; then
        local pkg src_file rel dst resolved
        for pkg in "${pkgs[@]}"; do
            while IFS= read -r -d '' src_file; do
                rel="${src_file#"$stow_dir/$pkg"/}"
                dst="$target_home/$rel"
                if [ -L "$dst" ]; then
                    resolved="$(readlink -f "$dst" 2>/dev/null || true)"
                    if [[ "$resolved" == "$stow_dir/$pkg/"* ]]; then
                        rm -f "$dst"
                    fi
                fi
            done < <(find "$stow_dir/$pkg" \( -type f -o -type l \) -print0)
        done
    fi
}

materialize_local_templates() {
    local repo_dir="$1"
    local target_home="$2"

    local pairs=(
        "templates/hypr/monitors.conf.example:.config/hypr/monitors.conf"
        "templates/hypr/UserConfigs/01-UserDefaults.conf.example:.config/hypr/UserConfigs/01-UserDefaults.conf"
        "templates/theming/qt5ct.conf.example:.config/qt5ct/qt5ct.conf"
        "templates/theming/qt6ct.conf.example:.config/qt6ct/qt6ct.conf"
    )

    local pair src_rel dst_rel src dst
    for pair in "${pairs[@]}"; do
        src_rel="${pair%%:*}"
        dst_rel="${pair#*:}"
        src="$repo_dir/$src_rel"
        dst="$target_home/$dst_rel"
        [ -f "$src" ] || continue
        if [ -e "$dst" ]; then
            echo "[template] Preserving existing local file: $dst"
            continue
        fi
        mkdir -p "$(dirname "$dst")"
        sed -e "s|__HOME__|$target_home|g" \
            -e "s|__TERM__|${DETECTED_TERM:-kitty}|g" \
            -e "s|__FILES__|${DETECTED_FILES:-thunar}|g" \
            -e "s|__BROWSER__|${DETECTED_BROWSER:-xdg-open \"https://\"}|g" \
            -e "s|__EDITOR__|${DETECTED_EDITOR:-nano}|g" \
            "$src" > "$dst"
        record_manifest "TEMPLATE" "$dst" ""
        echo "[template] Created local config: $dst"
    done

    # Generate adaptive Waybar dock-config only if not already present locally
    local dock_dst="$target_home/.config/waybar/dock-config"
    if [ ! -e "$dock_dst" ] && [ -d "$target_home/.config/waybar" ]; then
        generate_adaptive_dock_config "$dock_dst"
        record_manifest "TEMPLATE" "$dock_dst" ""
        echo "[template] Generated adaptive dock-config: $dock_dst"
    fi

    # NVIDIA driver-aware ENVariables (only if GPU + driver are actually loaded)
    local env_dst="$target_home/.config/hypr/UserConfigs/ENVariables.conf"
    if [ "${HAS_NVIDIA_GPU:-0}" -eq 1 ]; then
        if [ "${NVIDIA_DRIVER_READY:-0}" -eq 1 ]; then
            if [ -f "$env_dst" ] && ! grep -q "LIBVA_DRIVER_NAME,nvidia" "$env_dst" 2>/dev/null; then
                cat "$repo_dir/templates/hypr/UserConfigs/ENVariables.nvidia.conf.example" >> "$env_dst"
                echo "[gpu] Appended NVIDIA env vars (driver verified) to $env_dst"
            fi
        else
            echo "[warn] NVIDIA GPU detected, but proprietary driver is NOT loaded. Skipping NVIDIA env vars to prevent session failure."
        fi
    fi

    # Apply detected keyboard layout if UserSettings.conf has no kb_layout yet
    local user_settings="$target_home/.config/hypr/UserConfigs/UserSettings.conf"
    if [ -f "$user_settings" ] && ! grep -q "kb_layout" "$user_settings" 2>/dev/null; then
        printf '\ninput {\n    kb_layout = %s\n}\n' "${DETECTED_KB_LAYOUT:-us}" >> "$user_settings"
    fi
}

generate_adaptive_dock_config() {
    local dst="$1"
    local modules=()
    local defs=""

    if [ -n "${DETECTED_BROWSER_CMD:-}" ]; then
        modules+=('"custom/browser"')
        defs+="    \"custom/browser\": { \"format\": \"󰈹\", \"tooltip\": true, \"tooltip-format\": \"Browser\", \"on-click\": \"$DETECTED_BROWSER_CMD\" },\n"
    fi
    modules+=('"custom/terminal"')
    defs+="    \"custom/terminal\": { \"format\": \"\", \"tooltip\": true, \"tooltip-format\": \"Terminal\", \"on-click\": \"${DETECTED_TERM:-kitty}\" },\n"

    if [ -n "${DETECTED_EDITOR:-}" ]; then
        modules+=('"custom/editor"')
        defs+="    \"custom/editor\": { \"format\": \"󰰮\", \"tooltip\": true, \"tooltip-format\": \"Editor ($DETECTED_EDITOR)\", \"on-click\": \"$DETECTED_EDITOR\" },\n"
    fi
    if [ -n "${DETECTED_MUSIC:-}" ]; then
        modules+=('"custom/music"')
        defs+="    \"custom/music\": { \"format\": \"\", \"tooltip\": true, \"tooltip-format\": \"Music\", \"on-click\": \"$DETECTED_MUSIC\" },\n"
    fi

    local mod_list
    mod_list="$(IFS=', '; echo "${modules[*]}")"
    mkdir -p "$(dirname "$dst")"
    {
        printf '{\n    "name": "dock_inferior",\n    "layer": "top",\n    "position": "bottom",\n'
        printf '    "exclusive": false,\n    "height": 64,\n    "spacing": 6,\n    "ipc": true,\n'
        printf '    "on-sigusr1": "hide",\n    "on-sigusr2": "show",\n'
        printf '    "modules-center": [%s],\n' "$mod_list"
        printf '%b' "${defs%,\\n}"
        printf '\n}\n'
    } > "$dst"
}
