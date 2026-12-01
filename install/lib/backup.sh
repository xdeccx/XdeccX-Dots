#!/usr/bin/env bash
# Backup, manifest tracking, and rollback utilities

init_backup_session() {
    local target_home="$1"
    local state_dir="${XDG_STATE_HOME:-$target_home/.local/state}/dotfiles-backups"
    local ts
    ts="$(date +%Y%m%d-%H%M%S)"
    BACKUP_ROOT="$state_dir/$ts"
    MANIFEST_FILE="$BACKUP_ROOT/manifest.tsv"
    mkdir -p "$BACKUP_ROOT/files"
    : > "$MANIFEST_FILE"
    printf '# TYPE\tTARGET\tBACKUP_PATH\n' >> "$MANIFEST_FILE"
    export BACKUP_ROOT MANIFEST_FILE
}

record_manifest() {
    local rec_type="$1"
    local target="$2"
    local backup_path="${3:-}"
    printf '%s\t%s\t%s\n' "$rec_type" "$target" "$backup_path" >> "$MANIFEST_FILE"
}

backup_target() {
    local target="$1"
    local target_home="$2"
    [ -e "$target" ] || [ -L "$target" ] || return 0

    local rel="${target#"$target_home"/}"
    local dest="$BACKUP_ROOT/files/$rel"
    mkdir -p "$(dirname "$dest")"
    mv "$target" "$dest"
    record_manifest "BACKUP" "$target" "$dest"
}

rollback_from_manifest() {
    local manifest="${1:-$MANIFEST_FILE}"
    [ -f "$manifest" ] || { echo "No manifest found for rollback: $manifest" >&2; return 1; }

    echo "Executing rollback from $manifest..."
    # Reverse order so symlinks are removed before backups are restored
    tac "$manifest" | while IFS=$'\t' read -r rec_type target backup_path; do
        [ -z "$rec_type" ] || [[ "$rec_type" == \#* ]] && continue
        case "$rec_type" in
            SYMLINK|TEMPLATE)
                if [ -L "$target" ] || [ -f "$target" ]; then
                    rm -f "$target"
                fi
                ;;
            BACKUP)
                if [ -e "$backup_path" ] || [ -L "$backup_path" ]; then
                    mkdir -p "$(dirname "$target")"
                    rm -rf "$target"
                    mv "$backup_path" "$target"
                fi
                ;;
        esac
    done
    echo "Rollback complete."
}

find_latest_manifest() {
    local target_home="$1"
    local state_dir="${XDG_STATE_HOME:-$target_home/.local/state}/dotfiles-backups"
    [ -d "$state_dir" ] || return 1
    find "$state_dir" -maxdepth 2 -name "manifest.tsv" | sort | tail -n 1
}
