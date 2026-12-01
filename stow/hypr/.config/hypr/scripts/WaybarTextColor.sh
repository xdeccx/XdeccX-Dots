#!/usr/bin/env bash
# /* ---- Waybar text auto-contrast xdeccx ---- */
# Mede a luminosidade do wallpaper e escreve a cor do texto da topbar:
# wallpaper escuro -> texto branco | wallpaper claro -> texto escuro.
# O wallust usa sempre paleta escura, por isso não serve para isto.
# Chamado pelo WallustSwww.sh (que já resolve o wallpaper atual).
# Uso: WaybarTextColor.sh [caminho_wallpaper]

WALLPAPER="${1:-}"
TARGET="$HOME/.config/waybar/wallust/colors-text.css"

if [[ -z "$WALLPAPER" || ! -f "$WALLPAPER" ]]; then
    exit 0
fi

# Emite "texto-claro?(1/0)" + valores; o bash escreve o CSS.
# Modo escuro: texto branco + pills mais transparentes (0.08).
# Modo claro: texto escuro + pills como antes (0.12).
VALUES=$(python3 - "$WALLPAPER" <<'EOF' 2>/dev/null
import sys
from PIL import Image
try:
    img = Image.open(sys.argv[1]).convert("RGB")
    img.thumbnail((64, 64))
    px = list(img.getdata())
    n = len(px)
    lum = sum((0.2126 * r + 0.7152 * g + 0.0722 * b) for r, g, b in px) / (n * 255)
    if lum < 0.55:
        # w_pill = equivalente a camada dupla dos workspaces
        # (contentor 0.08 + botão 0.05): 1-(0.92*0.95) = 0.126
        print("#ffffff 0.08 0.05 0.20 0.15 0.18 0.13")
    else:
        # claro: 1-(0.88*0.92) = 0.1904
        print("#1a1a1e 0.12 0.08 0.30 0.22 0.28 0.19")
except Exception:
    print("")
EOF
)

if [[ -z "$VALUES" ]]; then
    exit 0
fi

# shellcheck disable=SC2086
set -- $VALUES
TEXT="$1"; BG="$2"; ALT="$3"; ACTIVE="$4"; HOVER="$5"; BORDER="$6"; PILL="$7"

mkdir -p "$(dirname "$TARGET")"
# Escrita ATÓMICA (temp + rename): a Waybar recarrega o CSS ao mudar e
# apanhar o ficheiro a meio (truncate+write) dava SIGABRT na principal
# e no relógio (partilham o ID D-Bus). tmp na mesma dir = mesmo fs.
TMP_FILE="$(mktemp "$(dirname "$TARGET")/.colors-text.XXXXXX" 2>/dev/null)" || exit 0
cat > "$TMP_FILE" <<EOF
/* gerado por WaybarTextColor.sh a cada wallpaper. Não editar. */
@define-color bar_text $TEXT;
@define-color w_bg alpha(#ffffff, $BG);
@define-color w_alt alpha(#ffffff, $ALT);
@define-color w_active alpha(#ffffff, $ACTIVE);
@define-color w_hover alpha(#ffffff, $HOVER);
@define-color w_border alpha(#ffffff, $BORDER);
@define-color w_pill alpha(#ffffff, $PILL);
EOF
mv -f "$TMP_FILE" "$TARGET" 2>/dev/null || { cp -f "$TMP_FILE" "$TARGET" 2>/dev/null; rm -f "$TMP_FILE"; } || true
