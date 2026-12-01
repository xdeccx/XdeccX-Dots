#!/usr/bin/env bash
# Modular, reversible dotfiles installer (GNU Stow + safe backups)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
STOW_DIR="$REPO_DIR/stow"

# shellcheck source=lib/detect.sh
. "$SCRIPT_DIR/lib/detect.sh"
# shellcheck source=lib/backup.sh
. "$SCRIPT_DIR/lib/backup.sh"
# shellcheck source=lib/packages.sh
. "$SCRIPT_DIR/lib/packages.sh"
# shellcheck source=lib/stow_manager.sh
. "$SCRIPT_DIR/lib/stow_manager.sh"
# shellcheck source=lib/optional_modules.sh
. "$SCRIPT_DIR/lib/optional_modules.sh"
# shellcheck source=lib/healthcheck.sh
. "$SCRIPT_DIR/lib/healthcheck.sh"

MINIMAL_PACKAGES=(hypr waybar wallust kitty rofi swaync wlogout theming zsh)
COMPLETE_PACKAGES=(hypr waybar wallust kitty rofi swaync wlogout theming zsh quickshell cava glava fastfetch btop)

ACTION="install"
PROFILE="complete"
TARGET_HOME="$HOME"
DRY_RUN=0
SKIP_PACKAGES=1
ALLOW_THIRD_PARTY=0
AUTO_YES=0
USE_FALLBACK_LINKER=0
WITH_WALLPAPERS="ask"
WALLPAPER_ARCHIVE=""
SELECTED_PACKAGES=("${COMPLETE_PACKAGES[@]}")

usage() {
    cat <<EOF
Usage: $(basename "$0") [OPTIONS]

Actions:
  --install              Install selected packages (default)
  --update               Update repository and restow packages
  --uninstall            Unstow packages and optionally restore backup
  --rollback             Restore the latest backup manifest
  --healthcheck          Run post-install verification
  --wallpapers           Optionally download the full wallpaper pack (~820 MB)

Options:
  --profile <name>       Profile: minimal | complete | custom (default: complete)
  --core                 Alias for --profile minimal
  --modules <a,b,c>      Comma-separated list of Stow packages (custom profile)
  --with-wallpapers      Automatically include the wallpaper pack during --install
  --no-wallpapers        Skip the wallpaper pack prompt during --install
  --wallpaper-archive <f> Use a local .tar.zst archive for the wallpaper pack
  --target <dir>         Target HOME directory (default: \$HOME)
  --dry-run              Simulate conflicts without modifying files
  --install-packages     Check and offer to install missing distro packages
  --allow-third-party    Allow prompting for COPR/AUR repositories
  --fallback-linker      Use symlink fallback when gnu stow is absent (for isolated tests)
  --yes                  Non-interactive confirmation for backups/linking
  -h, --help             Show this help
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --install) ACTION="install" ;;
        --update) ACTION="update" ;;
        --uninstall) ACTION="uninstall" ;;
        --rollback) ACTION="rollback" ;;
        --healthcheck) ACTION="healthcheck" ;;
        --wallpapers) ACTION="wallpapers" ;;
        --profile)
            PROFILE="${2:?Missing profile}"
            shift
            case "$PROFILE" in
                minimal) SELECTED_PACKAGES=("${MINIMAL_PACKAGES[@]}") ;;
                complete) SELECTED_PACKAGES=("${COMPLETE_PACKAGES[@]}") ;;
                custom) ;;
                *) echo "Unknown profile: $PROFILE" >&2; exit 1 ;;
            esac
            ;;
        --core) PROFILE="minimal"; SELECTED_PACKAGES=("${MINIMAL_PACKAGES[@]}") ;;
        --modules) PROFILE="custom"; IFS=',' read -r -a SELECTED_PACKAGES <<< "${2:?Missing modules}"; shift ;;
        --with-wallpapers) WITH_WALLPAPERS="yes" ;;
        --no-wallpapers) WITH_WALLPAPERS="no" ;;
        --wallpaper-archive) WALLPAPER_ARCHIVE="${2:?Missing archive}"; shift ;;
        --target) TARGET_HOME="${2:?Missing target}"; shift ;;
        --dry-run) DRY_RUN=1 ;;
        --install-packages) SKIP_PACKAGES=0 ;;
        --allow-third-party) ALLOW_THIRD_PARTY=1 ;;
        --fallback-linker) USE_FALLBACK_LINKER=1 ;;
        --yes) AUTO_YES=1 ;;
        -h|--help) usage; exit 0 ;;
        *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
    esac
    shift
done

run_detection

case "$ACTION" in
    healthcheck)
        run_healthcheck "$TARGET_HOME"
        exit $?
        ;;
    wallpapers)
        install_wallpaper_pack "$TARGET_HOME" "$WALLPAPER_ARCHIVE" "$AUTO_YES"
        exit $?
        ;;
    rollback)
        manifest="$(find_latest_manifest "$TARGET_HOME" || true)"
        [ -n "$manifest" ] || { echo "No backup manifest found in $TARGET_HOME" >&2; exit 1; }
        rollback_from_manifest "$manifest"
        exit 0
        ;;
    uninstall)
        echo "Unstowing packages from $TARGET_HOME: ${SELECTED_PACKAGES[*]}"
        unstow_packages "$STOW_DIR" "$TARGET_HOME" "$USE_FALLBACK_LINKER" "${SELECTED_PACKAGES[@]}"
        setup_glava_service "$TARGET_HOME" 0
        manifest="$(find_latest_manifest "$TARGET_HOME" || true)"
        if [ -n "$manifest" ]; then
            if [ "$AUTO_YES" -eq 1 ]; then
                rollback_from_manifest "$manifest"
            else
                read -r -p "Restore previous files from latest backup ($manifest)? [y/N] " ans
                [[ "$ans" =~ ^[Yy]$ ]] && rollback_from_manifest "$manifest"
            fi
        fi
        exit 0
        ;;
    update)
        if [ -d "$REPO_DIR/.git" ]; then
            git -C "$REPO_DIR" pull --ff-only || true
        fi
        init_backup_session "$TARGET_HOME"
        trap 'echo "Interrupted! Rolling back..."; rollback_from_manifest "$MANIFEST_FILE"; exit 1' ERR INT TERM
        apply_stow_packages "$STOW_DIR" "$TARGET_HOME" "$USE_FALLBACK_LINKER" "${SELECTED_PACKAGES[@]}"
        trap - ERR INT TERM
        run_healthcheck "$TARGET_HOME"
        exit $?
        ;;
    install)
        echo "=== System Detection ==="
        echo "Distro: $DISTRO_ID $DISTRO_VERSION ($PKG_MANAGER) | GPU: $GPU_VENDOR (NVIDIA driver: $NVIDIA_DRIVER_READY) | Laptop: $IS_LAPTOP | Audio: $AUDIO_BACKEND | XWayland: $HAS_XWAYLAND | KB: $DETECTED_KB_LAYOUT"
        echo "Apps: term=$DETECTED_TERM | files=$DETECTED_FILES | browser=$DETECTED_BROWSER_CMD | editor=$DETECTED_EDITOR"
        echo "Profile: $PROFILE | Target HOME: $TARGET_HOME"
        echo "Packages: ${SELECTED_PACKAGES[*]}"

        if [ "$SKIP_PACKAGES" -eq 0 ] || [ "$DRY_RUN" -eq 1 ]; then
            install_packages_for_distro "$REPO_DIR" "$DRY_RUN" "$ALLOW_THIRD_PARTY" "$PROFILE" "${SELECTED_PACKAGES[@]}"
        fi

        echo "=== Conflict Simulation ==="
        conflicts="$(simulate_stow_conflicts "$STOW_DIR" "$TARGET_HOME" "${SELECTED_PACKAGES[@]}")"
        if [ -n "$conflicts" ]; then
            echo "The following existing files will be backed up (NOT overwritten):"
            printf '%s\n' "$conflicts"
        else
            echo "No conflicts detected."
        fi

        if [ "$DRY_RUN" -eq 1 ]; then
            echo "[dry-run] Simulation complete. No changes made."
            exit 0
        fi

        if [ "$AUTO_YES" -eq 0 ]; then
            read -r -p "Proceed with backup and installation? [y/N] " ans
            [[ "$ans" =~ ^[Yy]$ ]] || { echo "Aborted by user."; exit 0; }
        fi

        init_backup_session "$TARGET_HOME"
        trap 'echo "Interrupted during install! Rolling back..."; rollback_from_manifest "$MANIFEST_FILE"; exit 1' ERR INT TERM

        apply_stow_packages "$STOW_DIR" "$TARGET_HOME" "$USE_FALLBACK_LINKER" "${SELECTED_PACKAGES[@]}"
        materialize_local_templates "$REPO_DIR" "$TARGET_HOME"
        mkdir -p "$TARGET_HOME/.cache/wallust-stage"

        trap - ERR INT TERM
        echo "Backup manifest saved at: $MANIFEST_FILE"

        if [ "$WITH_WALLPAPERS" = "yes" ]; then
            install_wallpaper_pack "$TARGET_HOME" "$WALLPAPER_ARCHIVE" "$AUTO_YES"
        elif [ "$WITH_WALLPAPERS" = "ask" ] && [ "$AUTO_YES" -eq 0 ]; then
            echo ""
            read -r -p "Would you like to download the optional wallpaper pack (176 images, ~820 MB)? [y/N] " wp_ans
            if [[ "$wp_ans" =~ ^[Yy]$ ]]; then
                install_wallpaper_pack "$TARGET_HOME" "$WALLPAPER_ARCHIVE" 1
            fi
        fi

        run_healthcheck "$TARGET_HOME"
        ;;
esac
