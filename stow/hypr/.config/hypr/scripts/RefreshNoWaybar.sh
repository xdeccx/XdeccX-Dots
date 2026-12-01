#!/usr/bin/env bash
# /* ---- 💫 https://github.com/JaKooLit 💫 ---- */  ##

# Modified version of Refresh.sh but waybar wont refresh
# Used by automatic wallpaper change
# Modified inorder to refresh rofi background, Wallust, SwayNC only
#
# Igual ao Refresh.sh no essencial: um lock partilhado (nunca dois
# refreshes a mexer nos mesmos processos), singletons em vez de
# pkill+crawl, e o Glava pedido AO WATCHER em vez de lançado daqui.

SCRIPTSDIR=$HOME/.config/hypr/scripts
UserScripts=$HOME/.config/hypr/UserScripts

file_exists() {
    [ -e "$1" ]
}

# =========================================================
# LOCK (mesmo lock do Refresh.sh: os dois mexem em quickshell/swaync)
# =========================================================
# Sem lock, Animations.sh/MonitorProfiles.sh corriam isto em paralelo com
# um Refresh.sh e as duas partes relançavam o mesmo quickshell.
LOCK_DIR="$HOME/.cache/refresh-waybar.lockdir"
LOCK_MAX_AGE=600
mkdir -p "$HOME/.cache" 2>/dev/null || true
_lock_wait=0
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
    _owner=$(cat "$LOCK_DIR/pid" 2>/dev/null || true)
    if [[ -n "$_owner" ]] && ! kill -0 "$_owner" 2>/dev/null; then
        rm -rf "$LOCK_DIR" 2>/dev/null || true
        continue
    fi
    if [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +"$((LOCK_MAX_AGE / 60))" 2>/dev/null)" ]; then
        rm -rf "$LOCK_DIR" 2>/dev/null || true
        continue
    fi
    _lock_wait=$((_lock_wait + 1))
    if [ "$_lock_wait" -ge 600 ]; then
        # nunca ficar sem refresh: preferir não-refrescar a bloquear para sempre
        exit 0
    fi
    sleep 0.1
done
echo "$$" > "$LOCK_DIR/pid" 2>/dev/null || true
trap '[ "$(cat "$LOCK_DIR/pid" 2>/dev/null)" = "$$" ] && rm -rf "$LOCK_DIR" 2>/dev/null; true' EXIT


# =========================================================
# HELPERS (copiados do Refresh.sh — mesma semântica, sem dependências)
# =========================================================
list_pids() {
    pgrep -f -- "$1" 2>/dev/null || true
}

wait_for_pids() {
    local tries="${1:-30}"; shift
    local i _p alive
    for ((i = 0; i < tries; i++)); do
        alive=0
        for _p in "$@"; do
            if [[ -n "${_p:-}" && -d "/proc/$_p" ]]; then
                alive=1; break
            fi
        done
        ((alive == 0)) && return 0
        sleep 0.1
    done
    for _p in "$@"; do
        [[ -n "${_p:-}" && -d "/proc/$_p" ]] && kill -KILL "$_p" 2>/dev/null || true
    done
    sleep 0.3
    return 0
}

stop_wait() {
    local tries="${1:-40}"; shift
    (( $# == 0 )) && return 0
    kill -TERM "$@" 2>/dev/null || true
    wait_for_pids "$tries" "$@"
    return 0
}

# Pedido de reload ao watcher do Glava (única autoridade do ciclo de vida)
request_glava() {
    command -v systemctl >/dev/null 2>&1 || return 0
    systemctl --user start glava-watcher.service >/dev/null 2>&1 || true
    local pid
    pid=$(systemctl --user show -p MainPID --value glava-watcher.service 2>/dev/null || true)
    [[ -z "$pid" || "$pid" == "0" ]] && return 0
    printf '%s' "$$" > "$HOME/.cache/glava-watcher.request" 2>/dev/null || true
    kill -USR1 "$pid" 2>/dev/null || true
    return 0
}


# =========================================================
# PROCEDIMENTO
# =========================================================

# Kill already running processes (com espera — kill sem espera + relanço
# = duas instâncias na janela de transição)
stop_wait 20 $(list_pids '^rofi( |$)')

# quickshell: NUNCA `pkill qs && qs &` — matava o modern-clock e o couple
# e relançava um `qs` sem -p (shell default), deixando o relógio morto
# para sempre. Só o couple é reiniciado, e só se não existir.
if ! pgrep -f 'qs -p .*/quickshell/couple' >/dev/null 2>&1; then
    nohup qs -p "$HOME/.config/quickshell/couple" >/dev/null 2>&1 &
    disown
fi

# Wallust refresh (synchronous to ensure colors are ready)
${SCRIPTSDIR}/WallustSwww.sh
sleep 0.2

# reload swaync
swaync-client --reload-config

# Glava topo: NOVO bars.glsl do wallust -> pedir ao watcher para
# reiniciar quando sair do fullscreen. Nunca lançar Glava.sh aqui
# (era um 2º lançador a competir com o watcher).
request_glava

# Relaunching rainbow borders if the script exists
sleep 1
if file_exists "${UserScripts}/RainbowBorders.sh"; then
    ${UserScripts}/RainbowBorders.sh &
fi


exit 0
