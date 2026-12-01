#!/usr/bin/env bash
# /* ---- Gravação de ecrã (wf-recorder) — bind SUPER SHIFT R ---- */
# Fedora não tem wl-screenrec; wf-recorder é o gravador Wayland default.
# Pasta de saída via xdg-user-dir (~/Videos, ~/Vídeos, …) — funciona em
# qualquer idioma. 1ª premição: começa; 2ª: para.

if pgrep -x wf-recorder >/dev/null 2>&1; then
    pkill -x wf-recorder
    notify-send -u normal "Gravação" "Parada."
    exit 0
fi

VID_DIR="$(xdg-user-dir VIDEOS 2>/dev/null || true)"
# sem user-dirs.dirs o xdg devolve $HOME → fallback para $HOME/Videos
if [ -z "$VID_DIR" ] || [ "$VID_DIR" = "$HOME" ]; then
    VID_DIR="$HOME/Videos"
fi
mkdir -p "$VID_DIR" || exit 1

SEL="$(slurp)" || exit 1
[ -n "$SEL" ] || exit 0

F="$VID_DIR/rec_$(date +%Y%m%d_%H%M%S).mp4"
nohup wf-recorder -g "$SEL" -f "$F" >/dev/null 2>&1 &
notify-send -u normal "Gravação" "A gravar em ${F#"$HOME"}/ — SUPER SHIFT R para parar."
