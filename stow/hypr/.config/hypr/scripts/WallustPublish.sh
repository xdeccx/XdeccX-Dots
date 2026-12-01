#!/usr/bin/env bash
# /* ---- Wallust publish atómico xdeccx ---- */
# Move os templates gerados pelo wallust de STAGING para os caminhos
# live com mv (rename atómico no mesmo filesystem). Sem isto, barra e
# Glava liam ficheiros a meio da escrita e crashavam (SIGABRT/SIGSEGV).
# Chamado por: WallustSwww.sh, WallpaperEffects.sh, ThemeChanger.sh.
# Idempotente: ignora staged em falta.

STAGE="$HOME/.cache/wallust-stage"

# Só publica se o staged for MAIS NOVO que o live: numa cache-hit o
# wallust não reescreve (staged velho) e o live já tem as cores certas
# dessa imagem — publicar cegamente andava as cores PARA TRÁS. Também
# protege de escritas falhadas/a meio.
publish_one() {
    local src="$STAGE/$1" dst="$2"
    if [[ ! -s "$src" ]]; then
        return 0
    fi
    # Publica se: live em falta, staged mais novo, ou conteúdo difere
    # (cobre mudanças no mesmo segundo e a granularidade do -nt).
    if [[ -e "$dst" ]] && ! [[ "$src" -nt "$dst" ]] \
        && cmp -s "$src" "$dst" 2>/dev/null; then
        return 0
    fi
    mkdir -p "$(dirname "$dst")"
    mv -f "$src" "$dst" 2>/dev/null || cp -f "$src" "$dst" 2>/dev/null || true
}

publish_one "colors-cava"             "$HOME/.config/cava/config"
publish_one "colors-hyprland.conf"    "$HOME/.config/hypr/wallust/wallust-hyprland.conf"
publish_one "colors-rofi.rasi"        "$HOME/.config/rofi/wallust/colors-rofi.rasi"
publish_one "colors-waybar.css"       "$HOME/.config/waybar/wallust/colors-waybar.css"
publish_one "colors-kitty.conf"       "$HOME/.config/kitty/kitty-themes/01-Wallust.conf"
publish_one "colors-ghostty.conf"     "$HOME/.config/ghostty/wallust.conf"
publish_one "qml_color.json"          "$HOME/.config/quickshell/qml_color.json"
publish_one "colors-glava"            "$HOME/.config/glava/bars.glsl"

exit 0
