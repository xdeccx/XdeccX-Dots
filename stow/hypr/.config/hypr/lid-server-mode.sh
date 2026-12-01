#!/usr/bin/env bash
if [ "$1" = "close" ]; then
  hyprctl dispatch dpms off
  command -v powerprofilesctl >/dev/null 2>&1 && powerprofilesctl set power-saver 2>/dev/null || true
  pkill -STOP mpvpaper 2>/dev/null || true
  pkill -STOP awww-daemon 2>/dev/null || true
elif [ "$1" = "open" ]; then
  hyprctl dispatch dpms on
  command -v powerprofilesctl >/dev/null 2>&1 && powerprofilesctl set balanced 2>/dev/null || true
  pkill -CONT mpvpaper 2>/dev/null || true
  pkill -CONT awww-daemon 2>/dev/null || true
fi
