#!/usr/bin/env bash
# Build the optional wallpaper pack archive from XDG PICTURES/wallpapers for GitHub Releases

set -euo pipefail

PIC_DIR="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")"
[ "$PIC_DIR" = "$HOME" ] && PIC_DIR="$HOME/Pictures"
SRC_DIR="${1:-$PIC_DIR/wallpapers}"
OUT_DIR="${2:-$(pwd)/dist}"
ARCHIVE_NAME="xdeccx-wallpapers.tar.zst"

[ -d "$SRC_DIR" ] || { echo "ERROR: Wallpaper directory not found: $SRC_DIR" >&2; exit 1; }
command -v zstd >/dev/null 2>&1 || { echo "ERROR: zstd is required to package the archive." >&2; exit 1; }

mkdir -p "$OUT_DIR"
COUNT=$(find "$SRC_DIR" -type f | wc -l)
SIZE=$(du -sh "$SRC_DIR" | cut -f1)

echo "[pack] Packaging $COUNT wallpapers ($SIZE) from $SRC_DIR..."
tar -C "$SRC_DIR" -I 'zstd -T0 -19' -cvf "$OUT_DIR/$ARCHIVE_NAME" . | tail -n 10
(
    cd "$OUT_DIR"
    sha256sum "$ARCHIVE_NAME" > "$ARCHIVE_NAME.sha256"
)
echo "[pack] Created: $OUT_DIR/$ARCHIVE_NAME ($(du -sh "$OUT_DIR/$ARCHIVE_NAME" | cut -f1))"
echo "[pack] Checksum: $OUT_DIR/$ARCHIVE_NAME.sha256"
