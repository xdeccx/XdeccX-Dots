#!/usr/bin/env bash
# /* ---- Glava topo xdeccx ---- */
# Visualizer atrás da Waybar: barras finas do topo para baixo,
# cores wallust (bars.glsl gerado pelo template colors-glava).
#
# LAUNCHER / RECONCILIADOR — não decide QUANDO correr (isso é o
# GlavaFullscreenWatcher.sh, a única autoridade do ciclo de vida).
# Este ficheiro aplica o estado desejado de forma idempotente:
#
#   * UMA instância POR MONITOR (não uma por sistema);
#   * geometria calculada do estado REAL do Hyprland:
#       x = monitor.x, y = monitor.y, largura = monitor.width / scale
#     (nunca a resolução principal, nunca a área virtual soma,
#      nunca um width = mon1 + mon2);
#   * fullscreen POR MONITOR: um fullscreen no monitor A só mata o
#     Glava do monitor A; o do monitor B continua;
#   * sem duplicados: qualquer processo glava fora do conjunto desejado
#     morre — sobram exatamente 1 por monitor, qualquer que seja o nº
#     de monitores;
#   * posicionamento por REALIMENTAÇÃO (GlavaPlace.py): o espaço de
#     coordenadas X11/XWayland não coincide com o lógico do Hyprland,
#     e no momento do `map` o compositor reescreve a posição do cliente.
#
# Chamado por: GlavaFullscreenWatcher.sh (via systemd) e por ninguém mais.
#
# Uso:
#   Glava.sh              -> reconciliar (matar o que não deve existir,
#                            lançar o que falta, corrigir geometria)
#   Glava.sh --restart    -> matar TODAS as instâncias e relançar
#                            (usado quando o bars.glsl / cores mudam)
#
# Códigos de saída (consumidos pelo watcher):
#   0 = ok (tudo o que devia estar vivo está vivo — ou nada devia estar)
#   2 = sem servidor X — NÃO lançou nada (evita SIGSEGV + coredump)
#   1 = falhou (instância desejada não sobreviveu)

HEIGHT=360
GLAVA_LOG="$HOME/.cache/glava.log"
WATCHER_LOG="$HOME/.cache/glava-watcher.log"
INSTANCES_FILE="$HOME/.cache/glava-instances"
LAYOUT_SHA_FILE="$HOME/.cache/glava-monitors.sha"
PLACE_HELPER="$HOME/.config/hypr/scripts/GlavaPlace.py"

MODE="reconcile"
case "${1:-}" in
    --restart) MODE="restart" ;;
    -h|--help) sed -n '2,36p' "$0"; exit 0 ;;
esac

# não deixar o log do glava crescer para sempre
if [[ -f "$GLAVA_LOG" ]] && (( $(wc -c < "$GLAVA_LOG" 2>/dev/null || echo 0) > 262144 )); then
    mv -f "$GLAVA_LOG" "$GLAVA_LOG.1" 2>/dev/null || true
fi

# Log de ações do reconciliador (mesmo ficheiro do watcher, prefixo próprio).
# Só escreve quando HÁ ação — é assim que se diagnosticam restarts.
logg() {
    local _f="$WATCHER_LOG"
    if [[ -f "$_f" ]] && (( $(wc -c < "$_f" 2>/dev/null || echo 0) > 262144 )); then
        mv -f "$_f" "$_f.1" 2>/dev/null || true
    fi
    printf '%s Glava.sh: %s\n' "$(date +%T)" "$*" >> "$_f" 2>/dev/null || true
}


# ---------------------------------------------------------
# DISPLAY obrigatório (glava é X11: XOpenDisplay(NULL) -> SIGSEGV)
# ---------------------------------------------------------
ensure_display() {
    [[ -n "${DISPLAY:-}" ]] && return 0
    local sock
    for sock in /tmp/.X11-unix/X*; do
        [[ -S "$sock" ]] || continue
        export DISPLAY=":${sock##*/X}"
        return 0
    done
    return 1
}

if ! ensure_display; then
    # Não lançar: um glava sem X morre dentro de XInternAtom/rd_new e
    # deixa um core (foram 338 coredumps por causa disto).
    exit 2
fi

# ---------------------------------------------------------
# HYPRLAND_INSTANCE_SIGNATURE (hyprctl não funciona sem ele)
# ---------------------------------------------------------
# O watcher exporta-o, mas este script também corre à mão e o env pode
# vir obsoleto/ausente (arranque antes do compositor, sessão antiga).
# Sem isto falhava tudo com "hyprctl indisponivel — nada a fazer".
ensure_hyprland_signature() {
    local runtime="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
    local sig="${HYPRLAND_INSTANCE_SIGNATURE:-}" newest
    if [[ -n "$sig" && -S "$runtime/hypr/$sig/.socket.sock" ]]; then
        return 0
    fi
    newest=$(find "$runtime/hypr" -name ".socket2.sock" -printf '%T@ %p\n' 2>/dev/null \
        | sort -n | tail -n 1 | cut -d' ' -f2-)
    [[ -n "$newest" && -S "$newest" ]] || return 1
    export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$(dirname "$newest")")"
    return 0
}

# Lock: dois Glava.sh sobrepostos (watcher + chamada manual) lançavam
# instâncias a mais. mkdir é atómico; dono por PID + stale >60s.
LOCK_DIR="$HOME/.cache/glava-launcher.lockdir"
mkdir -p "$HOME/.cache" 2>/dev/null || true

_lock_release() {
    # só o dono limpa (evita um ladrão apagar o lock do sucessor)
    if [[ -d "$LOCK_DIR" ]]; then
        local _owner
        _owner=$(cat "$LOCK_DIR/pid" 2>/dev/null || true)
        if [[ -z "$_owner" || "$_owner" == "$$" ]]; then
            rm -rf "$LOCK_DIR" 2>/dev/null || true
        fi
    fi
    true
}

_lock_acquire() {
    local _wait=0 _owner
    while ! mkdir "$LOCK_DIR" 2>/dev/null; do
        _owner=$(cat "$LOCK_DIR/pid" 2>/dev/null || true)
        # dono morto -> roubar na hora
        if [[ -n "$_owner" ]] && ! kill -0 "$_owner" 2>/dev/null; then
            rm -rf "$LOCK_DIR" 2>/dev/null || true
            continue
        fi
        # sem PID escrito / lock órfão -> stale após 60s
        if [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +1 2>/dev/null)" ]; then
            rm -rf "$LOCK_DIR" 2>/dev/null || true
            continue
        fi
        _wait=$((_wait + 1))
        if [ "$_wait" -ge 100 ]; then
            return 1
        fi
        sleep 0.1
    done
    printf '%s' "$$" > "$LOCK_DIR/pid" 2>/dev/null || true
    return 0
}

trap '_lock_release; exit 143' TERM
trap '_lock_release; exit 130' INT
trap '_lock_release' EXIT

if ! _lock_acquire; then
    # Outro Glava.sh está ativo e saudável: nada a fazer (idempotente)
    trap - TERM INT EXIT
    exit 0
fi


# ---------------------------------------------------------
# Utilidades de estado
# ---------------------------------------------------------
instance_alive() {
    local pid="$1"
    [[ -n "$pid" && "$pid" != "0" && -d "/proc/$pid" ]] || return 1
    [[ "$(cat "/proc/$pid/comm" 2>/dev/null || true)" == "glava" ]]
}

# O PID é um glava E pertence ao monitor escrito no ficheiro de estado.
# Se o processo não tiver o marcador (arranque antigo), aceita-se — o
# importante é nunca rejeitar uma instância legítima e entrar em loop.
instance_belongs() {
    local pid="$1" name="$2" cmd
    instance_alive "$pid" || return 1
    cmd=$(tr '\0' ' ' < "/proc/$pid/cmdline" 2>/dev/null || true)
    [[ "$cmd" != *settitle* ]] && return 0
    [[ "$cmd" == *"settitle GLava:$name"* ]] && return 0
    return 1
}

kill_pid() {
    local pid="$1"
    instance_alive "$pid" || return 0
    kill -TERM "$pid" 2>/dev/null || true
}

wait_gone() {
    local i p
    for i in {1..30}; do
        local left=0
        for p in "$@"; do
            instance_alive "$p" && left=1
        done
        (( left == 0 )) && return 0
        sleep 0.1
    done
    for p in "$@"; do
        instance_alive "$p" && kill -KILL "$p" 2>/dev/null
    done
    return 0
}


# ---------------------------------------------------------
# Estado REAL do Hyprland: monitores + fullscreen por monitor
# ---------------------------------------------------------
# Lógica (NUNCA "existe fullscreen em todo o sistema?"):
#   um monitor tem fullscreen se existir uma janela com .fullscreen != 0
#   que o próprio Hyprland associa a esse monitor (.monitor == id) e à
#   workspace que ele está a mostrar (.workspace.id == activeWorkspace.id
#   ou == specialWorkspace.id). A associação vem dos ids reportados pelo
#   compositor — nada de índices inventados.
read_hypr_state() {
    ensure_hyprland_signature || true
    MON_JSON=$(hyprctl monitors -j 2>/dev/null) || return 1
    CLI_JSON=$(hyprctl clients -j 2>/dev/null) || CLI_JSON='[]'
    printf '%s' "$MON_JSON" | jq -e 'type == "array" and length > 0' >/dev/null 2>&1 || return 1
    printf '%s' "$CLI_JSON"  | jq -e 'type == "array"' >/dev/null 2>&1 || CLI_JSON='[]'
    return 0
}

# TSV: nome<TAB>x<TAB>y<TAB>largura<TAB>altura<TAB>fs(0|1)
desired_state() {
    jq -rn --argjson m "$MON_JSON" --argjson c "$CLI_JSON" --argjson H "$HEIGHT" '
        [ $m[]
          | select((.disabled // false) != true)
          | . as $mon
          | ([ $c[]
               | select( ((.fullscreen // 0) != 0)
                         and (.monitor == $mon.id)
                         and ((.mapped // true) == true)
                         and ((.hidden // false) != true)
                         and ( .workspace.id == $mon.activeWorkspace.id
                               or .workspace.id == $mon.specialWorkspace.id ) )
             ] | length) as $nfs
          | { name: $mon.name,
              x: ($mon.x | round),
              y: ($mon.y | round),
              w: (($mon.width / $mon.scale) | round),
              h: ([ $H, ($mon.height / $mon.scale) ] | min | round),
              fs: (if $nfs > 0 then 1 else 0 end) }
        ]
        | .[]
        | "\(.name)\t\(.x)\t\(.y)\t\(.w)\t\(.h)\t\(.fs)"
    '
}

# Assinatura do layout: se mudar (HDMI ligado/desligado, resolução,
# posição, escala, rotação, monitor novo) a geometria aplicada deixa de
# servir e tudo é recolocado com base no estado atual — nunca coordenadas
# antigas.
current_layout_sha() {
    printf '%s' "$MON_JSON" | jq -r '
        .[] | select((.disabled // false) != true)
            | "\(.name):\(.id):\(.x),\(.y),\(.width),\(.height),\(.scale),\(.transform)"' 2>/dev/null \
        | sha1sum | cut -d' ' -f1
}

layout_changed() {
    local cur old
    cur=$(current_layout_sha) || return 0
    old=$(cat "$LAYOUT_SHA_FILE" 2>/dev/null || true)
    [[ -n "$cur" && "$cur" != "$old" ]]
}

mark_layout_applied() {
    local cur tmp
    cur=$(current_layout_sha) || return 0
    tmp="$LAYOUT_SHA_FILE.tmp.$$"
    printf '%s' "$cur" > "$tmp" 2>/dev/null && mv -f "$tmp" "$LAYOUT_SHA_FILE" 2>/dev/null
}


# ---------------------------------------------------------
# Lançamento de UMA instância (uma por monitor)
# ---------------------------------------------------------
# O título é único por monitor e serve para identificar a janela no X
# (GlavaPlace.py) e no hyprctl; o mesmo texto fica no /proc/pid/cmdline
# e permite matar apenas a instância certa.
launch_one() {
    local name="$1" x="$2" y="$3" w="$4" h="$5"
    # x/y são só uma pista inicial: no momento do map o Hyprland reescreve
    # a posição X11 com uma regra própria, por isso quem garante o encaixe
    # exato é o GlavaPlace.py, depois de a janela estar mapeada.
    glava --desktop \
        -r "settitle GLava:$name" \
        -r "setgeometry $x $y $w $h" \
        >>"$GLAVA_LOG" 2>&1 &
    printf '%s' "$!"
}


# ---------------------------------------------------------
# Reconcile
# ---------------------------------------------------------
reconcile() {
    local killed=0 launched=0 failed=0 placed=0
    local p n x y w h fs line got layout_new=0 cli_ok=0
    local fs_monitors=""
    local -A WANT HAVE NEW
    local -a lines

    if ! read_hypr_state; then
        logg "hyprctl indisponivel — nada a fazer"
        return 1
    fi

    mapfile -t lines < <(desired_state)
    if (( ${#lines[@]} == 0 )); then
        logg "sem monitores reportados pelo Hyprland"
        return 1
    fi

    layout_changed && layout_new=1

    # --- o que DEVE existir -------------------------------------
    for line in "${lines[@]}"; do
        IFS=$'\t' read -r n x y w h fs <<< "$line"
        [[ -z "$n" ]] && continue
        if [[ "$fs" == "1" ]]; then
            fs_monitors="$fs_monitors $n"
            continue
        fi
        WANT[$n]="$x $y $w $h"
    done
    fs_monitors="${fs_monitors# }"

    # --- o que EXISTE (e é realmente nosso) ----------------------
    if [[ -f "$INSTANCES_FILE" ]]; then
        while IFS=$'\t' read -r n p _rest; do
            [[ -z "$n" || -z "$p" ]] && continue
            instance_belongs "$p" "$n" && HAVE[$n]="$p"
        done < "$INSTANCES_FILE"
    fi

    # --- --restart: tudo para fora ------------------------------
    if [[ "$MODE" == "restart" ]]; then
        for n in "${!HAVE[@]}"; do
            kill_pid "${HAVE[$n]}"; killed=$((killed + 1)); unset "HAVE[$n]"
        done
        layout_new=1
    fi

    # --- matar instâncias cujo monitor já não as quer ------------
    for n in "${!HAVE[@]}"; do
        if [[ -z "${WANT[$n]+x}" ]]; then
            kill_pid "${HAVE[$n]}"; killed=$((killed + 1)); unset "HAVE[$n]"
        fi
    done

    # --- matar ORFÃS/DUPLICADOS ---------------------------------
    # Qualquer processo glava que não esteja associado a um monitor
    # desejado morre. É isto que garante "exatamente 1 por monitor"
    # mesmo depois de um crash, de um Refresh repetido ou de um
    # monitor desaparecer (funciona com 1, 2, 3... monitores).
    for p in $(pgrep -x glava 2>/dev/null || true); do
        local is_kept=0
        for n in "${!HAVE[@]}"; do
            [[ "${HAVE[$n]}" == "$p" ]] && is_kept=1
        done
        if (( is_kept == 0 )); then
            kill -TERM "$p" 2>/dev/null && killed=$((killed + 1))
        fi
    done

    if (( killed > 0 )); then
        wait_gone $(pgrep -x glava 2>/dev/null || true)
        # O XWayland precisa de libertar as janelas mortas antes de criar
        # outras na mesma zona (sem isto vinham crashes em rajada).
        sleep 2
        logg "matou $killed instancia(s) | fullscreen em: ${fs_monitors:-nenhum}"
    fi

    # --- lançar o que falta -------------------------------------
    for n in "${!WANT[@]}"; do
        if [[ -z "${HAVE[$n]+x}" ]] || ! instance_alive "${HAVE[$n]}"; then
            read -r x y w h <<< "${WANT[$n]}"
            HAVE[$n]=$(launch_one "$n" "$x" "$y" "$w" "$h")
            NEW[$n]=1
            launched=$((launched + 1))
        fi
    done

    printf '%s' "$CLI_JSON" | jq -e 'type == "array"' >/dev/null 2>&1 && cli_ok=1

    # --- posicionar --------------------------------------------
    # Só corre o helper Python quando é realmente preciso:
    #   * o layout mudou, ou
    #   * acabámos de lançar, ou
    #   * a geometria lógica observada difere da desejada (barato: vem
    #     do hyprctl clients que já lemos para o fullscreen).
    for n in "${!WANT[@]}"; do
        read -r x y w h <<< "${WANT[$n]}"
        instance_alive "${HAVE[$n]}" || continue

        if (( layout_new == 0 )) && [[ -z "${NEW[$n]+x}" ]]; then
            (( cli_ok )) || continue
            got=$(printf '%s' "$CLI_JSON" | jq -r --arg t "GLava:$n" \
                '[.[] | select(.title == $t)][0]
                 | if . == null then "" else "\(.at[0]) \(.at[1]) \(.size[0]) \(.size[1])" end')
            [[ "$got" == "$x $y $w $h" ]] && continue
        fi

        if python3 "$PLACE_HELPER" "GLava:$n" "$x" "$y" "$w" "$h"; then
            placed=$((placed + 1))
        else
            logg "AVISO: nao consegui posicionar '$n' em $x,$y ${w}x${h}"
        fi
    done

    # --- verificar que o desejado está vivo ----------------------
    for n in "${!WANT[@]}"; do
        instance_alive "${HAVE[$n]}" || failed=$((failed + 1))
    done

    # --- estado persistente (o watcher usa-o para detectar mortes)
    local tmp="$INSTANCES_FILE.tmp.$$"
    : > "$tmp"
    for n in "${!WANT[@]}"; do
        read -r x y w h <<< "${WANT[$n]}"
        printf '%s\t%s\t%s\t%s\t%s\t%s\n' \
            "$n" "${HAVE[$n]:-0}" "$x" "$y" "$w" "$h" >> "$tmp"
    done
    mv -f "$tmp" "$INSTANCES_FILE" 2>/dev/null || true

    mark_layout_applied

    (( placed > 0 )) && logg "geometria reposta em $placed instancia(oes)"
    (( launched > 0 )) && logg "lançou $launched instancia(oes) | monitores: $(printf '%s ' "${!WANT[@]}")"

    if (( failed > 0 )); then
        logg "FALHOU: $failed instancia(oes) desejada(s) nao vivas"
        return 1
    fi
    return 0
}


reconcile
rc=$?
trap - TERM INT EXIT
_lock_release
exit $rc
