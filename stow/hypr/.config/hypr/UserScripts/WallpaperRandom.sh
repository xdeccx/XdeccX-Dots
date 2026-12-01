#!/usr/bin/env bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##
# Script for Random Wallpaper ( CTRL ALT W)

PICTURES_DIR="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")"
wallDIR="$PICTURES_DIR/wallpapers"
# sem user-dirs.dirs o xdg devolve $HOME → procura as pastas reais
if [[ -z "$PICTURES_DIR" || ! -d "$wallDIR" ]]; then
  for _cand in "$HOME/Imagens" "$HOME/Pictures"; do
    [[ -d "$_cand/wallpapers" ]] && PICTURES_DIR="$_cand" && wallDIR="$_cand/wallpapers" && break
  done
fi
SCRIPTSDIR="$HOME/.config/hypr/scripts"

mapfile -d '' PICS < <(find -L "${wallDIR}" -type f \( -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.png" -o -iname "*.pnm" -o -iname "*.tga" -o -iname "*.tiff" -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.farbfeld" -o -iname "*.gif" \) -print0)

if [[ ${#PICS[@]} -eq 0 ]]; then
  notify-send "Wallpapers" "Nenhuma imagem encontrada em $wallDIR" 2>/dev/null
  exit 1
fi

RANDOMPICS="${PICS[$((RANDOM % ${#PICS[@]}))]}"


# Transition config
FPS=30
TYPE="random"
DURATION=1
BEZIER=".43,1.19,1,.4"
SWWW_PARAMS="--transition-fps $FPS --transition-type $TYPE --transition-duration $DURATION --transition-bezier $BEZIER"


# awww nativo (ex-swww). `awww query` evita lançar 2º daemon -> SIGABRT.
if ! awww query >/dev/null 2>&1; then
  nohup awww-daemon >/dev/null 2>&1 & disown
  for _ in {1..20}; do
    awww query >/dev/null 2>&1 && break
    sleep 0.1
  done
fi
awww img "${RANDOMPICS}" $SWWW_PARAMS

wait $!
"$SCRIPTSDIR/WallustSwww.sh" &&

wait $!
sleep 2
"$SCRIPTSDIR/Refresh.sh" --light

