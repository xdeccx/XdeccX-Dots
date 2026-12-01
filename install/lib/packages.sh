#!/usr/bin/env bash
# Profile-aware dependency verification, deduplication, and safe package installation

# Reads a section ([core], [complete], [copr], [aur], [optional]) from a manifest file
read_manifest_section() {
    local file="$1"
    local section="$2"
    [ -f "$file" ] || return 0
    awk -v sec="[$section]" '
        /^\[.*\]/ { in_sec = ($0 == sec); next }
        in_sec && !/^[[:space:]]*#/ && NF { gsub(/^[[:space:]]+|[[:space:]]+$/, ""); print }
    ' "$file"
}

# Resolves deduplicated list of official packages for the chosen profile & modules
resolve_profile_packages() {
    local repo_dir="$1"
    local profile="$2"
    shift 2
    local modules=("$@")

    local manifest=""
    case "$PKG_MANAGER" in
        dnf) manifest="$repo_dir/install/packages/fedora.txt" ;;
        pacman) manifest="$repo_dir/install/packages/arch.txt" ;;
        *) return 0 ;;
    esac

    local raw=()
    while IFS= read -r p; do raw+=("$p"); done < <(read_manifest_section "$manifest" "core")

    if [ "$profile" = "complete" ]; then
        while IFS= read -r p; do raw+=("$p"); done < <(read_manifest_section "$manifest" "complete")
    fi

    # Add module-specific optional packages without duplicates
    local opt_map="$repo_dir/install/packages/optional.txt"
    if [ -f "$opt_map" ]; then
        local m line mod pkg_fed pkg_arch
        for m in "${modules[@]}"; do
            while IFS=: read -r mod pkg_fed pkg_arch; do
                [[ -z "$mod" || "$mod" == \#* ]] && continue
                if [ "$mod" = "$m" ]; then
                    [ "$PKG_MANAGER" = "dnf" ] && raw+=("$pkg_fed")
                    [ "$PKG_MANAGER" = "pacman" ] && raw+=("$pkg_arch")
                fi
            done < "$opt_map"
        done
    fi

    # Deduplicate while preserving order
    printf '%s\n' "${raw[@]}" | awk '!seen[$0]++'
}

check_min_dependencies() {
    local missing=()
    local cmd
    for cmd in hyprland waybar wallust kitty rofi swaync hyprlock hypridle grim slurp swappy wl-copy cliphist python3 jq bc socat notify-send xdg-user-dir; do
        if ! _has_cmd "$cmd"; then
            missing+=("$cmd")
        fi
    done

    if ! _has_cmd awww && ! _has_cmd swww; then
        missing+=("awww")
    fi

    if ! _has_cmd stow; then
        missing+=("stow")
    fi

    if [ "${#missing[@]}" -gt 0 ]; then
        echo "[deps] Missing core commands: ${missing[*]}"
        return 1
    fi
    echo "[deps] All core commands are present."
    return 0
}

check_fonts_and_cursors() {
    local missing_fonts=()
    if command -v fc-list >/dev/null 2>&1; then
        fc-list : family | grep -qi "JetBrainsMono Nerd Font" || missing_fonts+=("JetBrainsMono Nerd Font")
        fc-list : family | grep -qi "FantasqueSansM Nerd Font" || missing_fonts+=("FantasqueSansM Nerd Font")
    fi
    if [ "${#missing_fonts[@]}" -gt 0 ]; then
        echo "[fonts] Missing recommended Nerd Fonts: ${missing_fonts[*]}"
        echo "        Hyprland/Waybar/Kitty will still start using system fallback fonts,"
        echo "        but Nerd Font icons require installing them from https://www.nerdfonts.com/font-downloads"
    else
        echo "[fonts] Recommended Nerd Fonts detected."
    fi
}

install_packages_for_distro() {
    local repo_dir="$1"
    local dry_run="${2:-0}"
    local allow_third_party="${3:-0}"
    local profile="${4:-complete}"
    shift 4
    local modules=("$@")

    local resolved=()
    while IFS= read -r p; do
        [ -n "$p" ] && resolved+=("$p")
    done < <(resolve_profile_packages "$repo_dir" "$profile" "${modules[@]}")

    if [ "$dry_run" -eq 1 ]; then
        echo "[dry-run] Profile '$profile' resolved ${#resolved[@]} unique official packages for $DISTRO_ID ($PKG_MANAGER):"
        printf '  %s\n' "${resolved[*]}"
        check_fonts_and_cursors
        return 0
    fi

    case "$PKG_MANAGER" in
        dnf)
            local to_install=()
            local pkg
            for pkg in "${resolved[@]}"; do
                rpm -q "$pkg" >/dev/null 2>&1 || to_install+=("$pkg")
            done

            if [ "${#to_install[@]}" -gt 0 ]; then
                echo "[dnf] Official packages to install: ${to_install[*]}"
                read -r -p "Proceed with 'sudo dnf install' for official packages? [y/N] " ans
                if [[ "$ans" =~ ^[Yy]$ ]]; then
                    sudo dnf install -y "${to_install[@]}"
                fi
            else
                echo "[dnf] All selected official packages are already installed."
            fi

            echo ""
            echo "[notice] Third-party COPR packages (quickshell, wallust, awww, wlogout) are NOT enabled automatically."
            echo "         Origin: Fedora COPR (errornointernet/quickshell, solopasha/hyprland)."
            echo "         Risk: Community-maintained repositories outside official Fedora QA."
            if [ "$allow_third_party" -eq 1 ]; then
                read -r -p "Authorize enabling COPR repositories and installing missing COPR tools? [y/N] " copr_ans
                if [[ "$copr_ans" =~ ^[Yy]$ ]]; then
                    sudo dnf copr enable -y errornointernet/quickshell || true
                    sudo dnf copr enable -y solopasha/hyprland || true
                    sudo dnf install -y quickshell wallust awww wlogout || true
                fi
            fi
            ;;
        pacman)
            echo "[pacman] Arch Linux resolved official packages: ${resolved[*]}"
            echo "         AUR packages (quickshell-git, wallust, awww, wlogout) require explicit user authorization."
            ;;
        *)
            echo "[warn] Unsupported/untested package manager ($PKG_MANAGER). Install dependencies manually."
            ;;
    esac
    check_fonts_and_cursors
}
