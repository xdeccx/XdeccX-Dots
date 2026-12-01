#!/usr/bin/env bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
rofi_theme="$HOME/.config/rofi/config-emoji.rasi"
data_file="$SCRIPT_DIR/emoji-data.txt"
msg='** note ** 👀 Click or Return to choose || Ctrl V to Paste'

if pidof rofi > /dev/null; then
  pkill rofi
fi

[ -f "$data_file" ] || exit 1

rofi -i -dmenu -mesg "$msg" -config "$rofi_theme" < "$data_file" | \
  awk '{print $1}' | \
  head -n 1 | \
  tr -d '\n' | \
  wl-copy
