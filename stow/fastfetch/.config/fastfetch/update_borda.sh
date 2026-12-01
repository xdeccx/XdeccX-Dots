#!/usr/bin/env bash

# 1. Vai buscar a color4 (cor de acento) ao CSS do Wallust
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}"
FF_DIR="$CONFIG_DIR/fastfetch"
WALLUST_CSS="$CONFIG_DIR/waybar/wallust/colors-waybar.css"

command -v magick >/dev/null 2>&1 || exit 0
[ -f "$FF_DIR/avatar.png" ] || exit 0

COR=""
if [ -f "$WALLUST_CSS" ]; then
    COR=$(grep "color4" "$WALLUST_CSS" | grep -o '#[0-9a-fA-F]*' | head -1)
fi

if [ -z "$COR" ]; then
    COR="#76C79D"
fi

# 2. Descobre a largura (W) e altura (H) originais da imagem
W=$(magick identify -format "%w" "$FF_DIR/avatar.png")
H=$(magick identify -format "%h" "$FF_DIR/avatar.png")

# 3. Cria uma margem exterior transparente e desenha a borda só nessa margem
magick "$FF_DIR/avatar.png" \
    -bordercolor none -border 8 \
    -fill none -stroke "$COR" -strokewidth 16 \
    -draw "rectangle 0,0 $((W+15)),$((H+15))" \
    "$FF_DIR/avatar_borda.png"
