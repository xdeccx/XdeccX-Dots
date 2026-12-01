#!/usr/bin/env bash
# Independent optional modules: Waylandar, Qylock, GLava

WAYLANDAR_REPO="https://github.com/samjoshuadud/waylandar.git"
WAYLANDAR_COMMIT="e7ce830"

QYLOCK_REPO="https://github.com/Darkkal44/qylock.git"
QYLOCK_COMMIT="5193107"

# Optional personal wallpaper pack (hosted separately via GitHub Releases due to 820 MB size)
WALLPAPER_PACK_URL="${WALLPAPER_PACK_URL:-}"
WALLPAPER_PACK_SHA256="${WALLPAPER_PACK_SHA256:-}"
WALLPAPER_PACK_SIZE="820 MB"
WALLPAPER_PACK_COUNT="176"

install_wallpaper_pack() {
    local target_home="$1"
    local local_archive="${2:-}"
    local auto_yes="${3:-0}"
    local pic_dir
    pic_dir="$(HOME="$target_home" xdg-user-dir PICTURES 2>/dev/null || echo "$target_home/Pictures")"
    [ "$pic_dir" = "$target_home" ] && pic_dir="$target_home/Pictures"
    local dest="$pic_dir/wallpapers"

    echo "=== Optional Wallpaper Pack ==="
    echo "[wallpapers] Files: $WALLPAPER_PACK_COUNT images | Total size: ~$WALLPAPER_PACK_SIZE"
    echo "[wallpapers] Destination: $dest (existing wallpapers will NOT be overwritten)"

    if [ -z "$local_archive" ] && [ -z "$WALLPAPER_PACK_URL" ]; then
        echo "[wallpapers] Notice: No release archive URL configured yet (WALLPAPER_PACK_URL is unset)."
        echo "             After creating the GitHub Release, export WALLPAPER_PACK_URL or set it in optional_modules.sh."
        echo "             For local/offline tests, pass --wallpaper-archive <path/to/xdeccx-wallpapers.tar.zst>."
        return 0
    fi

    if [ "$auto_yes" -eq 0 ]; then
        read -r -p "Download and install all wallpapers into $dest? [y/N] " ans
        [[ "$ans" =~ ^[Yy]$ ]] || { echo "[wallpapers] Skipped by user."; return 0; }
    fi

    local tmp_dir
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' RETURN

    local archive="$tmp_dir/wallpapers.tar.zst"
    if [ -n "$local_archive" ]; then
        [ -f "$local_archive" ] || { echo "[wallpapers] ERROR: Archive not found: $local_archive" >&2; return 1; }
        echo "[wallpapers] Using local archive: $local_archive"
        cp "$local_archive" "$archive"
    else
        echo "[wallpapers] Downloading from: $WALLPAPER_PACK_URL"
        curl -fL --progress-bar "$WALLPAPER_PACK_URL" -o "$archive"
    fi

    if [ -n "$WALLPAPER_PACK_SHA256" ]; then
        echo "[wallpapers] Verifying SHA-256 checksum..."
        printf '%s  %s\n' "$WALLPAPER_PACK_SHA256" "$archive" | sha256sum -c -
    else
        echo "[wallpapers] Archive size verified: $(du -sh "$archive" | cut -f1)"
    fi

    mkdir -p "$dest"
    echo "[wallpapers] Extracting files to $dest (preserving existing files)..."
    local before_count after_count
    before_count=$(find "$dest" -type f | wc -l)
    tar --skip-old-files -I zstd -xvf "$archive" -C "$dest" | while IFS= read -r entry; do
        echo "  + $entry"
    done
    after_count=$(find "$dest" -type f | wc -l)
    echo "[wallpapers] Done! Total files in $dest: $after_count (added $((after_count - before_count)) new files)."
}

install_waylandar() {
    local target_home="$1"
    local dest="$target_home/waylandar"
    if [ -d "$dest" ]; then
        echo "[waylandar] Already present at $dest"
        return 0
    fi
    echo "[waylandar] Origin: $WAYLANDAR_REPO (MIT License, pinned commit $WAYLANDAR_COMMIT)"
    read -r -p "Clone Waylandar into $dest? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || return 0
    git clone "$WAYLANDAR_REPO" "$dest"
    git -C "$dest" checkout "$WAYLANDAR_COMMIT"

    local patch_file
    patch_file="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)/patches/waylandar-ws10-hidden.patch"
    if [ -f "$patch_file" ] && ! grep -q 'activeWsId !== 10' "$dest/frontend/widget.qml" 2>/dev/null; then
        echo "[waylandar] Hiding widget on WS10 (dashboard workspace)"
        patch -p1 -d "$dest" < "$patch_file"
    fi
}

uninstall_waylandar() {
    local target_home="$1"
    local dest="$target_home/waylandar"
    if [ -d "$dest" ]; then
        rm -rf "$dest"
        echo "[waylandar] Removed $dest"
    fi
}

install_qylock() {
    local target_home="$1"
    local dest="$target_home/qylock"
    if [ -d "$dest" ]; then
        echo "[qylock] Already present at $dest"
        return 0
    fi
    echo "[qylock] Origin: $QYLOCK_REPO (GPL-3.0, pinned commit $QYLOCK_COMMIT)"
    read -r -p "Clone Qylock into $dest? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || return 0
    git clone "$QYLOCK_REPO" "$dest"
    git -C "$dest" checkout "$QYLOCK_COMMIT"
}

uninstall_qylock() {
    local target_home="$1"
    rm -rf "$target_home/qylock" "$target_home/.local/share/quickshell-lockscreen"
    echo "[qylock] Removed optional Qylock files"
}

setup_glava_service() {
    local target_home="$1"
    local enable="${2:-1}"
    if ! command -v systemctl >/dev/null 2>&1; then
        return 0
    fi
    # Only touch systemd if operating on real active HOME
    [ "$target_home" = "$HOME" ] || return 0

    systemctl --user daemon-reload >/dev/null 2>&1 || true
    if [ "$enable" -eq 1 ] && command -v glava >/dev/null 2>&1; then
        systemctl --user enable --now glava-watcher.service >/dev/null 2>&1 || true
    else
        systemctl --user disable --now glava-watcher.service >/dev/null 2>&1 || true
    fi
}
