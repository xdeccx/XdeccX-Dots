#!/usr/bin/env bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##
# Wallust: derive colors from the current wallpaper and update templates
# Usage: WallustSwww.sh [absolute_path_to_wallpaper]

set -euo pipefail

# Inputs and paths
passed_path="${1:-}"
# awww (ex-swww): cache agora é versionado -> ~/.cache/awww/<versão>/<MONITOR>
# Ex.: ~/.cache/awww/0.12.1/eDP-1 (ficheiro binário com o path no fim)
resolve_awww_cache_dir() {
  local base="$HOME/.cache/awww"
  if [[ -d "$base" ]]; then
    # usa a versão mais recente que contenha ficheiros de monitor
    local latest=""
    latest=$(ls -1v "$base" 2>/dev/null | tail -n 1)
    if [[ -n "${latest:-}" && -d "$base/$latest" ]]; then
      printf '%s/%s/' "$base" "$latest"
      return 0
    fi
    printf '%s/' "$base"
    return 0
  fi
  # fallback legado swww (shim)
  printf '%s/' "$HOME/.cache/swww"
}
cache_dir="$(resolve_awww_cache_dir)"
rofi_link="$HOME/.config/rofi/.current_wallpaper"
wallpaper_current="$HOME/.config/hypr/wallpaper_effects/.wallpaper_current"
read_cached_wallpaper() {
  local cache_file="$1"
  if [[ -f "$cache_file" ]]; then
    # ficheiro de cache do awww tem NULs e prefixo (ex. crop:center Lanczos3 /path)
    # extrai o último path absoluto existente no ficheiro
    tr '\0' '\n' < "$cache_file" 2>/dev/null | grep -o '/[^ ]\+' | while read -r candidate; do
      # o path pode vir colado a metadados; tenta o sufixo existente mais longo
      local p="$candidate"
      while [[ -n "$p" ]]; do
        if [[ -f "$p" ]]; then
          printf '%s\n' "$p"
          return 0
        fi
        # corta pelo fim até achar ficheiro existente (ex. thumbs)
        p="${p%/*}"
        [[ "$p" == /* ]] || break
      done
    done | tail -n 1
  fi
}

read_wallpaper_from_query() {
  local monitor="$1"
  # awww nativo primeiro; swww é só shim com warning no stderr
  local query_out=""
  if command -v awww >/dev/null 2>&1; then
    query_out="$(awww query 2>/dev/null || true)"
  elif command -v swww >/dev/null 2>&1; then
    query_out="$(swww query 2>/dev/null || true)"
  fi
  [[ -n "$query_out" ]] || return 0
  printf '%s\n' "$query_out" | awk -v mon="$monitor" '
    # formato novo awww 0.11+: ": eDP-1: 1280x720, scale: 1.5, currently displaying: image: /path"
    /currently displaying: image:/ {
      # extrai monitor: remove ":" inicial e corta no primeiro ":"
      line=$0
      sub(/^:[[:space:]]*/, "", line)
      cur=line
      sub(/:.*$/, "", cur)
      if (cur == mon) {
        sub(/^.*currently displaying: image:[[:space:]]*/, "", line)
        print line
        exit
      }
    }
    # formato antigo swww: "Monitor eDP-1:" + "image: /path"
    /^Monitor/ {
      cur=$2
      gsub(":", "", cur)
    }
    /image:/ && cur==mon {
      sub(/^.*image: /,"")
      print
      exit
    }
  '
}

# Helper: get focused monitor name (prefer JSON)
get_focused_monitor() {
  if command -v jq >/dev/null 2>&1; then
    hyprctl monitors -j | jq -r '.[] | select(.focused) | .name'
  else
    hyprctl monitors | awk '/^Monitor/{name=$2} /focused: yes/{print name}'
  fi
}

# Determine wallpaper_path
wallpaper_path=""
if [[ -n "$passed_path" && -f "$passed_path" ]]; then
  wallpaper_path="$passed_path"
else
  # Try to read from awww cache for the focused monitor, with a short retry loop
  current_monitor="$(get_focused_monitor)"
  cache_file="$cache_dir$current_monitor"

  # Wait briefly for awww to write its cache after an image change
  for i in {1..10}; do
    if [[ -f "$cache_file" ]]; then
      break
    fi
    sleep 0.1
  done

  if [[ -f "$cache_file" ]]; then
    # The first non-filter line is the original wallpaper path
    wallpaper_path="$(read_cached_wallpaper "$cache_file")"
  fi

  if [[ -z "$wallpaper_path" ]]; then
    wallpaper_path="$(read_wallpaper_from_query "$current_monitor")"
  fi
fi

if [[ -z "${wallpaper_path:-}" || ! -f "$wallpaper_path" ]]; then
  # Nothing to do; avoid failing loudly so callers can continue
  exit 0
fi

# Update helpers that depend on the path
ln -sf "$wallpaper_path" "$rofi_link" || true
mkdir -p "$(dirname "$wallpaper_current")"
cp -f "$wallpaper_path" "$wallpaper_current" || true

# Ensure Ghostty directory exists so Wallust can write target even if Ghostty isn't installed
mkdir -p "$HOME/.config/ghostty" || true
wait_for_templates() {
  local start_ts="$1"
  shift
  local files=("$@")
  for _ in {1..50}; do
    local ready=true
    for file in "${files[@]}"; do
      if [[ ! -s "$file" ]]; then
        ready=false
        break
      fi
      local mtime
      mtime=$(stat -c %Y "$file" 2>/dev/null || echo 0)
      if (( mtime < start_ts )); then
        ready=false
        break
      fi
    done
    $ready && return 0
    sleep 0.1
  done
  return 1
}

# Run wallust and WaybarTextColor in parallel; wallust writes synchronously to staging
mkdir -p "$HOME/.cache/wallust-stage" || true
wallust run -s "$wallpaper_path" &
_pid_wallust=$!

if [ -x "$HOME/.config/hypr/scripts/WaybarTextColor.sh" ]; then
  "$HOME/.config/hypr/scripts/WaybarTextColor.sh" "$wallpaper_path" &
  _pid_text=$!
else
  _pid_text=""
fi

wait "$_pid_wallust" || true
[ -n "$_pid_text" ] && wait "$_pid_text" || true

# Publicação atómica stage -> live (mv = rename, ficheiros completos)
if [ -x "$HOME/.config/hypr/scripts/WallustPublish.sh" ]; then
  bash "$HOME/.config/hypr/scripts/WallustPublish.sh" || true
fi

# Live reload Kitty & CAVA with new Wallust colors
if pidof kitty >/dev/null 2>&1; then
  for pid in $(pidof kitty); do kill -SIGUSR1 "$pid" 2>/dev/null || true; done
fi
if pidof cava >/dev/null 2>&1; then
  for pid in $(pidof cava); do kill -SIGUSR1 "$pid" 2>/dev/null || true; done
fi

# Normalize Ghostty palette syntax in case ':' was used by older files
if [ -f "$HOME/.config/ghostty/wallust.conf" ]; then
  sed -i -E 's/^(\s*palette\s*=\s*)([0-9]{1,2}):/\1\2=/' "$HOME/.config/ghostty/wallust.conf" 2>/dev/null || true
fi

# Light wait for Ghostty colors file to be present then signal Ghostty to reload (SIGUSR2)
for _ in 1 2 3; do
  [ -s "$HOME/.config/ghostty/wallust.conf" ] && break
  sleep 0.1
done
if pidof ghostty >/dev/null; then
  for pid in $(pidof ghostty); do kill -SIGUSR2 "$pid" 2>/dev/null || true; done
fi

# Waybar: NÃO sinalizar. As barras aplicam o CSS regenerado SOZINHAS
# (auto-reload, provado em teste). O killall -SIGUSR2 que estava aqui
# matava a principal e o relógio (só a dock, dona do nome D-Bus,
# sobrevive) — era esse o "refresh feio". Nada a fazer aqui.

disown 2>/dev/null || true
