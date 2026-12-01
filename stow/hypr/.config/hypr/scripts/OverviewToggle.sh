#!/usr/bin/env bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  #
# Overview toggle wrapper - tries Quickshell (-p path) first, falls back to AGS

set -euo pipefail

OVERVIEW_PATH="$HOME/.config/quickshell/overview"

# 1) Try Quickshell via IPC using explicit path
if [ -d "$OVERVIEW_PATH" ] && command -v qs >/dev/null 2>&1; then
  if pgrep -f "qs -p .*quickshell/overview" >/dev/null 2>&1; then
    if qs ipc -p "$OVERVIEW_PATH" call overview toggle >/dev/null 2>&1; then
      exit 0
    fi
  fi

  # Start if not running and toggle once loaded
  qs -p "$OVERVIEW_PATH" >/dev/null 2>&1 &
  sleep 0.8
  if qs ipc -p "$OVERVIEW_PATH" call overview toggle >/dev/null 2>&1; then
    exit 0
  fi
fi

# 2) Fall back to AGS template
if command -v ags >/dev/null 2>&1; then
  pkill rofi || true
  if ags -t 'overview' >/dev/null 2>&1; then
    exit 0
  fi
  ags >/dev/null 2>&1 &
  sleep 0.6
  if ags -t 'overview' >/dev/null 2>&1; then
    exit 0
  fi
fi

notify-send "Overview" "Neither Quickshell nor AGS is available" -u low 2>/dev/null || true
exit 1
