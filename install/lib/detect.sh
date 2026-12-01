#!/usr/bin/env bash
# Hardware, OS, driver, and application detection (read-only, mockable for isolated tests)

_has_cmd() {
    local cmd="$1"
    if [ "${DOTFILES_MOCK_COMMANDS+set}" = "set" ]; then
        printf ',%s,' "$DOTFILES_MOCK_COMMANDS" | grep -q ",$cmd,"
        return $?
    fi
    command -v "$cmd" >/dev/null 2>&1
}

_has_flatpak() {
    local app_id="$1"
    if [ "${DOTFILES_MOCK_FLATPAKS+set}" = "set" ]; then
        printf ',%s,' "$DOTFILES_MOCK_FLATPAKS" | grep -q ",$app_id,"
        return $?
    fi
    command -v flatpak >/dev/null 2>&1 && flatpak info "$app_id" >/dev/null 2>&1
}

detect_distro() {
    DISTRO_ID="unknown"
    DISTRO_VERSION="unknown"
    PKG_MANAGER="unknown"
    if [ -r /etc/os-release ]; then
        # shellcheck disable=SC1091
        . /etc/os-release
        DISTRO_ID="${ID:-unknown}"
        DISTRO_VERSION="${VERSION_ID:-unknown}"
    fi
    case "$DISTRO_ID" in
        fedora) PKG_MANAGER="dnf" ;;
        arch|endeavouros|cachyos) PKG_MANAGER="pacman" ;;
        opensuse*|sles) PKG_MANAGER="zypper" ;;
        ubuntu|debian|pop|linuxmint) PKG_MANAGER="apt" ;;
    esac
    export DISTRO_ID DISTRO_VERSION PKG_MANAGER
}

detect_gpu() {
    GPU_VENDOR="unknown"
    IS_HYBRID_GPU=0
    HAS_AMD_GPU=0
    HAS_INTEL_GPU=0
    HAS_NVIDIA_GPU=0
    NVIDIA_DRIVER_READY=0

    local vga=""
    if [ -n "${DOTFILES_MOCK_LSPCI:-}" ]; then
        vga="$DOTFILES_MOCK_LSPCI"
    elif command -v lspci >/dev/null 2>&1; then
        vga="$(lspci | grep -iE 'vga|3d|display' || true)"
    fi

    printf '%s' "$vga" | grep -qiE '\bamd\b|\bati\b|radeon|amdgpu' && HAS_AMD_GPU=1
    printf '%s' "$vga" | grep -qi 'intel' && HAS_INTEL_GPU=1
    printf '%s' "$vga" | grep -qi 'nvidia' && HAS_NVIDIA_GPU=1

    local gpu_count=$((HAS_AMD_GPU + HAS_INTEL_GPU + HAS_NVIDIA_GPU))
    if [ "$gpu_count" -gt 1 ]; then
        IS_HYBRID_GPU=1
        GPU_VENDOR="hybrid"
    elif [ "$HAS_NVIDIA_GPU" -eq 1 ]; then
        GPU_VENDOR="nvidia"
    elif [ "$HAS_AMD_GPU" -eq 1 ]; then
        GPU_VENDOR="amd"
    elif [ "$HAS_INTEL_GPU" -eq 1 ]; then
        GPU_VENDOR="intel"
    fi

    # Distinguish hardware detection from actual driver availability
    if [ "$HAS_NVIDIA_GPU" -eq 1 ]; then
        if [ -n "${DOTFILES_MOCK_NVIDIA_DRIVER:-}" ]; then
            NVIDIA_DRIVER_READY="$DOTFILES_MOCK_NVIDIA_DRIVER"
        elif [ -d /sys/module/nvidia ] || command -v nvidia-smi >/dev/null 2>&1; then
            NVIDIA_DRIVER_READY=1
        fi
    fi

    export GPU_VENDOR IS_HYBRID_GPU HAS_AMD_GPU HAS_INTEL_GPU HAS_NVIDIA_GPU NVIDIA_DRIVER_READY
}

detect_chassis_and_input() {
    IS_LAPTOP=0
    HAS_BATTERY=0
    HAS_TOUCHPAD=0

    if [ -n "${DOTFILES_MOCK_BATTERY:-}" ]; then
        HAS_BATTERY="$DOTFILES_MOCK_BATTERY"
        IS_LAPTOP="$DOTFILES_MOCK_BATTERY"
    elif ls /sys/class/power_supply/BAT* >/dev/null 2>&1; then
        HAS_BATTERY=1
        IS_LAPTOP=1
    fi

    if [ -n "${DOTFILES_MOCK_TOUCHPAD:-}" ]; then
        HAS_TOUCHPAD="$DOTFILES_MOCK_TOUCHPAD"
    elif grep -qi "touchpad" /proc/bus/input/devices 2>/dev/null; then
        HAS_TOUCHPAD=1
    fi

    export IS_LAPTOP HAS_BATTERY HAS_TOUCHPAD
}

detect_monitors() {
    MONITOR_COUNT=0
    if [ -n "${DOTFILES_MOCK_MONITORS:-}" ]; then
        MONITOR_COUNT="$DOTFILES_MOCK_MONITORS"
    elif command -v hyprctl >/dev/null 2>&1 && [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
        MONITOR_COUNT="$(hyprctl monitors -j 2>/dev/null | jq 'length' 2>/dev/null || echo 0)"
    elif ls /sys/class/drm/card*-*/status >/dev/null 2>&1; then
        MONITOR_COUNT="$(grep -c '^connected$' /sys/class/drm/card*-*/status 2>/dev/null || echo 0)"
    fi
    export MONITOR_COUNT
}

detect_audio_and_xwayland() {
    AUDIO_BACKEND="none"
    if _has_cmd wpctl || _has_cmd pipewire; then
        AUDIO_BACKEND="pipewire"
    elif _has_cmd pactl; then
        AUDIO_BACKEND="pulseaudio"
    fi

    HAS_XWAYLAND=0
    if [ -n "${DOTFILES_MOCK_XWAYLAND:-}" ]; then
        HAS_XWAYLAND="$DOTFILES_MOCK_XWAYLAND"
    elif _has_cmd Xwayland; then
        HAS_XWAYLAND=1
    fi

    export AUDIO_BACKEND HAS_XWAYLAND
}

detect_keyboard_layout() {
    DETECTED_KB_LAYOUT="us"
    if [ -n "${DOTFILES_MOCK_KB_LAYOUT:-}" ]; then
        DETECTED_KB_LAYOUT="$DOTFILES_MOCK_KB_LAYOUT"
    elif command -v localectl >/dev/null 2>&1; then
        local layout
        layout="$(localectl status 2>/dev/null | awk -F: '/X11 Layout|VC Keymap/{gsub(/^[ \t]+/, "", $2); print $2; exit}' || true)"
        if [ -n "$layout" ] && [ "$layout" != "(unset)" ]; then
            DETECTED_KB_LAYOUT="${layout%%-*}"
        fi
    fi
    export DETECTED_KB_LAYOUT
}

detect_default_apps() {
    # Terminal
    DETECTED_TERM="kitty"
    for t in kitty foot alacritty wezterm ghostty konsole gnome-terminal; do
        if _has_cmd "$t"; then DETECTED_TERM="$t"; break; fi
    done

    # Browser (native + Flatpak)
    DETECTED_BROWSER='xdg-open "https://"'
    DETECTED_BROWSER_CMD=""
    if _has_flatpak "one.ablaze.floorp"; then
        DETECTED_BROWSER='flatpak run one.ablaze.floorp "https://"'
        DETECTED_BROWSER_CMD="flatpak run one.ablaze.floorp"
    elif _has_cmd floorp; then
        DETECTED_BROWSER='floorp "https://"'
        DETECTED_BROWSER_CMD="floorp"
    elif _has_cmd firefox; then
        DETECTED_BROWSER='firefox "https://"'
        DETECTED_BROWSER_CMD="firefox"
    elif _has_flatpak "org.mozilla.firefox"; then
        DETECTED_BROWSER='flatpak run org.mozilla.firefox "https://"'
        DETECTED_BROWSER_CMD="flatpak run org.mozilla.firefox"
    elif _has_cmd chromium; then
        DETECTED_BROWSER='chromium "https://"'
        DETECTED_BROWSER_CMD="chromium"
    elif _has_cmd google-chrome; then
        DETECTED_BROWSER='google-chrome "https://"'
        DETECTED_BROWSER_CMD="google-chrome"
    fi

    # File manager
    DETECTED_FILES="xdg-open ."
    for fm in thunar dolphin nautilus nemo pcmanfm; do
        if _has_cmd "$fm"; then DETECTED_FILES="$fm"; break; fi
    done

    # Code editor
    DETECTED_EDITOR="${EDITOR:-nano}"
    for ed in zed code codium nvim hx kate nano; do
        if _has_cmd "$ed"; then DETECTED_EDITOR="$ed"; break; fi
    done

    # Media player
    DETECTED_MEDIA=""
    for mp in mpv vlc totem; do
        if _has_cmd "$mp"; then DETECTED_MEDIA="$mp"; break; fi
    done
    if [ -z "$DETECTED_MEDIA" ] && _has_flatpak "io.mpv.Mpv"; then
        DETECTED_MEDIA="flatpak run io.mpv.Mpv"
    fi

    # Music app
    DETECTED_MUSIC=""
    if _has_flatpak "com.spotify.Client"; then
        DETECTED_MUSIC="flatpak run com.spotify.Client"
    elif _has_cmd spotify; then
        DETECTED_MUSIC="spotify"
    elif _has_cmd amberol; then
        DETECTED_MUSIC="amberol"
    elif _has_cmd elisa; then
        DETECTED_MUSIC="elisa"
    fi

    export DETECTED_TERM DETECTED_BROWSER DETECTED_BROWSER_CMD DETECTED_FILES DETECTED_EDITOR DETECTED_MEDIA DETECTED_MUSIC
}

run_detection() {
    detect_distro
    detect_gpu
    detect_chassis_and_input
    detect_monitors
    detect_audio_and_xwayland
    detect_keyboard_layout
    detect_default_apps
}
