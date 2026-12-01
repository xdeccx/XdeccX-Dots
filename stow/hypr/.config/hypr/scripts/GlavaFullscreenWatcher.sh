#!/usr/bin/env bash
# /* ---- Glava fullscreen watcher xdeccx ---- */
#
# ÚNICA AUTORIDADE para o ciclo de vida do Glava.
#   - decide QUANDO o Glava.sh corre (nada mais o lança)
#   - reinicia quando ~/.config/glava/bars.glsl muda (hash em
#     ~/.cache/glava-bars.sha) para aplicar as cores do wallust
#   - deteta layout novo/removido e instâncias mortas e acorda o launcher
#
# NOTA — ARRANQUE ANTES DO COMPOSITOR (bug corrigido, era o "não abre"):
#   o serviço nasce ~1s ANTES de o Hyprland criar o seu socket, e a
#   versão antiga só voltava a chamar discover_socket() quando o socat
#   já tinha existido (SOCAT_PID != ""). Com o 1º descoberta falhada,
#   SOCAT_PID ficava vazio para SEMPRE -> HYPRLAND_INSTANCE_SIGNATURE
#   nunca era exportado -> hyprctl falhava em todos os reconciles
#   ("hyprctl indisponivel") e o glava nunca nascia. Agora tenta
#   (re)descobrir o socket enquanto não houver socat vivo.
#
# O QUE NÃO DECIDE DAQUI: a geometria nem o fullscreen.
#   Isso é estado do Hyprland e é aplicado pelo Glava.sh, que trata
#   CADA MONITOR individualmente (1 instância por monitor, fullscreen do
#   monitor A não esconde o Glava do monitor B). Aqui só se decide
#   "correr agora / correr com --restart".
#
# ARRANQUE: exclusivamente via
#     systemctl --user start glava-watcher.service
#   Nenhum outro script executa este ficheiro diretamente — é isso que
#   garante uma única autoridade (Restart=always no .service cobre crashes).
#
# PEDIDOS DE RELOAD: Refresh.sh / RefreshNoWaybar.sh escrevem
#     ~/.cache/glava-watcher.request
#   e enviam SIGUSR1 (mantido por compatibilidade).
#
# NOTA — porquê o FIFO (bug corrigido):
#   em bash um trap só é executado ENTRE comandos. A versão anterior
#   bloqueava em `socat | while read ...` (nunca termina enquanto o
#   Hyprland vive), pelo que o SIGUSR1 do Refresh.sh ficava adiado para
#   SEMPRE: o reload/restart do Glava nunca acontecia pelo caminho do
#   sinal. Aqui o socat escreve num FIFO, o loop principal lê com
#   `read -t 1` e os traps correm com latência máxima de 1s.
#
# NOTA — DISPLAY (bug corrigido, era a causa dos 338 coredumps):
#   o glava é uma app X11 (XWayland). Corre via systemd SEM DISPLAY no
#   ambiente -> XOpenDisplay devolve NULL -> SIGSEGV dentro de
#   XInternAtom/rd_new. Por isso DISPLAY é derivado de /tmp/.X11-unix
#   antes de qualquer arranque, e sem servidor X NÃO se lança nada
#   (em vez de lançar um processo que morre e deixa core).

GLAVA_LAUNCHER="$HOME/.config/hypr/scripts/Glava.sh"
GLAVA_CONFIG="$HOME/.config/glava/bars.glsl"
GLAVA_SHA_FILE="$HOME/.cache/glava-bars.sha"
REQUEST_FILE="$HOME/.cache/glava-watcher.request"
EVENTS_FIFO="$HOME/.cache/glava-watcher.events"

RECONCILE_INTERVAL=10   # reconcile completo periódico, em segundos
MAX_FAILS=3             # N lançamentos falhados seguidos...
FAIL_BACKOFF=60         # ...antes de esperar estes segundos (anti core-loop)

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
SOCK=""
SOCAT_PID=""
FAIL_COUNT=0
NEXT_ATTEMPT=0          # baseado em $SECONDS
LAST_RECONCILE=-99999
REQUEST_PENDING=0


# ---------------------------------------------------------
# Socket do Hyprland (a signature muda a cada reinício)
# ---------------------------------------------------------
discover_socket() {
    local current="$RUNTIME_DIR/hypr/${HYPRLAND_INSTANCE_SIGNATURE}/.socket2.sock"
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" && -S "$current" ]]; then
        SOCK="$current"
        return 0
    fi
    local newest
    newest=$(find "$RUNTIME_DIR/hypr" -name ".socket2.sock" -printf '%T@ %p\n' 2>/dev/null | sort -n | tail -n 1 | cut -d' ' -f2-)
    if [[ -n "$newest" && -S "$newest" ]]; then
        export HYPRLAND_INSTANCE_SIGNATURE="$(basename "$(dirname "$newest")")"
        SOCK="$newest"
        return 0
    fi
    SOCK=""
    return 1
}


# ---------------------------------------------------------
# DISPLAY para o glava (XWayland)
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


# ---------------------------------------------------------
# Hash do bars.glsl (mantém a deteção por hash já existente)
# ---------------------------------------------------------
current_sha() {
    local out
    out=$(sha1sum -- "$GLAVA_CONFIG" 2>/dev/null) || return 1
    printf '%s' "${out%% *}"
}

# Hash observado NA DECISÃO de reiniciar (config_changed -> run_glava).
# mark_applied escreve EXATAMENTE este valor: reler o hash depois do
# Glava.sh correr engolia qualquer publicação do bars.glsl que acontecesse
# durante o arranque (reproduzido: publicado 20:54:07, sha atualizado
# sem nenhum "restart: bars.glsl mudou" -> glava ficava com cores velhas).
PENDING_SHA=""

config_changed() {
    [[ -s "$GLAVA_CONFIG" ]] || return 1
    # Sem atalho por mtime (-ot): o sha é reescrito em CADA reconcile
    # bem-sucedido, logo o mtime dele é sempre "agora" e passaria a
    # dizer "não mudou" logo a seguir a qualquer publicação — escondendo
    # a mudança para sempre. sha1sum de um ficheiro de ~1KB por
    # reconcile (1x/10s + rajadas de eventos) é desprezável.
    local cur old
    cur=$(current_sha) || return 1
    old=$(cat "$GLAVA_SHA_FILE" 2>/dev/null || true)
    [[ -n "$cur" && "$cur" != "$old" ]] || return 1
    PENDING_SHA="$cur"
    return 0
}

# Só grava o hash DEPOIS de o arranque --restart ter funcionado: um
# arranque que falhou nunca "consume" a mudança (era assim que uma troca
# de wallpaper ficava invisível para sempre).
mark_applied() {
    local tmp
    # Nunca reler current_sha aqui: escreve o hash capturado na decisão.
    [[ -n "$PENDING_SHA" ]] || return 1
    tmp="$GLAVA_SHA_FILE.tmp.$$"
    printf '%s' "$PENDING_SHA" > "$tmp" 2>/dev/null && mv -f "$tmp" "$GLAVA_SHA_FILE" 2>/dev/null
    return 0
}


# ---------------------------------------------------------
# Estado das instâncias (escrito pelo Glava.sh)
# ---------------------------------------------------------
INSTANCES_FILE="$HOME/.cache/glava-instances"
WATCHER_LOG="$HOME/.cache/glava-watcher.log"

# Log só quando HÁ ação (para diagnosticar restarts inexplicáveis).
# Roda o ficheiro para não crescer para sempre.
logw() {
    local _f="$WATCHER_LOG"
    if [[ -f "$_f" ]] && (( $(wc -c < "$_f" 2>/dev/null || echo 0) > 262144 )); then
        mv -f "$_f" "$_f.1" 2>/dev/null || true
    fi
    printf '%s %s\n' "$(date +%T)" "$*" >> "$_f" 2>/dev/null || true
}

# Alguma instância que o Glava.sh diz que devia estar viva, morreu?
# (barato: lê /proc, não faz hyprctl nem pgrep)
instances_incomplete() {
    # sem estado ainda -> deixa o reconcile periódico (10s) tratar disso,
    # em vez de correr o launcher de segundo a segundo.
    [[ -f "$INSTANCES_FILE" ]] || return 1
    local total=0 live=0 n p
    while IFS=$'\t' read -r n p _rest; do
        [[ -z "$n" || -z "$p" || "$p" == "0" ]] && continue
        total=$((total + 1))
        if [[ -d "/proc/$p" ]] && [[ "$(cat "/proc/$p/comm" 2>/dev/null || true)" == "glava" ]]; then
            live=$((live + 1))
        fi
    done < "$INSTANCES_FILE"
    (( live < total ))
}


# ---------------------------------------------------------
# Correr o launcher (com backoff para não gerar coredumps em série)
# ---------------------------------------------------------
run_glava() {
    local mode="$1" rc now

    # sem servidor X não se lança nada: glava -> XOpenDisplay(NULL) -> SIGSEGV
    ensure_display || return 1

    printf -v now '%(%s)T' -1
    if (( FAIL_COUNT >= MAX_FAILS )) && (( now < NEXT_ATTEMPT )); then
        return 1
    fi

    # Só aqui é que a mudança é realmente aplicada: logar em reconcile
    # encheava o log a cada 10s enquanto o arranque continuava a falhar.
    [[ -n "$mode" ]] && logw "restart: bars.glsl mudou"

    bash "$GLAVA_LAUNCHER" $mode
    rc=$?

    if (( rc == 0 )); then
        # Sucesso: um arranque que falhou nunca "consume" a mudança
        # (era assim que uma troca de wallpaper ficava invisível para
        # sempre). As ações do Glava.sh ficam registadas por ele próprio
        # no mesmo log.
        FAIL_COUNT=0
        # Mas só um --restart É que aplica cores novas. Numa corrida
        # "normal" (mode="") o launcher pode ter arrancado ANTES da
        # publicação do bars.glsl; gravar o hash aqui apagaria a mudança
        # sem reiniciar -> barra do glava nunca mudava de cor.
        if [[ -n "$mode" ]]; then
            mark_applied
        fi
        return 0
    fi

    logw "RECONCILE FALHOU rc=$rc modo=${mode:-normal}"

    # rc 2 = "ainda não existe servidor X" — não conta como falha
    if (( rc != 2 )); then
        FAIL_COUNT=$((FAIL_COUNT + 1))
        if (( FAIL_COUNT >= MAX_FAILS )); then
            printf -v now '%(%s)T' -1
            NEXT_ATTEMPT=$(( now + FAIL_BACKOFF ))
        fi
    fi
    return 1
}


# ---------------------------------------------------------
# Reconcile — decide QUANDO aplicar o estado (o QUÊ é do Glava.sh)
# ---------------------------------------------------------
reconcile() {
    local mode="" i cur
    printf -v LAST_RECONCILE '%(%s)T' -1

    # Até 3 voltas: se o bars.glsl mudar ENQUANTO o Glava.sh corre, o
    # hash gravado é o da decisão (PENDING_SHA) e já não corresponde ao
    # ficheiro -> a próxima volta desta mesma função trata-o já, em vez
    # de ficar pendente até ao reconcile periódico seguinte (10s).
    for i in 1 2 3; do
        PENDING_SHA=""
        mode=""
        if config_changed; then
            # cores novas -> força relançar para recarregar os shaders.
            # O log acontece em run_glava, quando a tentativa é feita.
            mode="--restart"
        fi

        if ! run_glava "$mode"; then
            return 1   # falhou -> backoff/retry trata disto na próxima
        fi
        [[ "$mode" == "--restart" ]] || return 0  # não havia mudança nova
        [[ -n "$PENDING_SHA" ]] || return 0
        cur=$(current_sha 2>/dev/null || true)
        [[ -n "$cur" && "$cur" != "$PENDING_SHA" ]] || return 0
    done
    return 0
}


# ---------------------------------------------------------
# Fim / socat
# ---------------------------------------------------------
start_socat() {
    discover_socket || return 1
    command -v socat >/dev/null 2>&1 || return 1
    socat -U - "UNIX-CONNECT:$SOCK" >> "$EVENTS_FIFO" 2>/dev/null &
    SOCAT_PID=$!
    return 0
}

# (Re)descobre o socket do Hyprland enquanto não houver socat vivo.
# Cobre: corrida no arranque (socket ainda não existe), socat morto e
# reinício do compositor (signature novo). Só faz log quando o
# signature muda — sem isso seria uma linha por segundo.
ensure_socat() {
    if [[ -n "$SOCAT_PID" ]] && kill -0 "$SOCAT_PID" 2>/dev/null; then
        return 0
    fi
    SOCAT_PID=""
    local prev="${HYPRLAND_INSTANCE_SIGNATURE:-}"
    if ! discover_socket; then
        return 1
    fi
    if [[ "$HYPRLAND_INSTANCE_SIGNATURE" != "$prev" ]]; then
        logw "socket do Hyprland: ${HYPRLAND_INSTANCE_SIGNATURE:-?}"
    fi
    start_socat || true
    return 0
}

cleanup() {
    [[ -n "$SOCAT_PID" ]] && kill "$SOCAT_PID" 2>/dev/null
    exec 3>&- 2>/dev/null || true
    rm -f "$EVENTS_FIFO" 2>/dev/null || true
}

handle_request() {
    REQUEST_PENDING=1
}

trap 'handle_request' USR1
trap 'cleanup; exit 0' TERM INT
trap 'cleanup' EXIT


# ---------------------------------------------------------
# Arranque
# ---------------------------------------------------------
mkdir -p "$HOME/.cache" 2>/dev/null || true
rm -f "$EVENTS_FIFO" 2>/dev/null || true
mkfifo "$EVENTS_FIFO" 2>/dev/null || true
# O_RDWR nunca bloqueia nem vê EOF: se o socat morrer, o read só expira.
exec 3<> "$EVENTS_FIFO" 2>/dev/null || exit 1

ensure_socat || true

# Estado inicial: garante que o Glava existe logo no arranque,
# mesmo que o bars.glsl não tenha mudado desde a sessão anterior.
reconcile


# ---------------------------------------------------------
# Loop principal
# ---------------------------------------------------------
# Cada iteração: espera até 1s por um evento (deixa correr os traps
# pendentes), drena a rajada inteira (coalesce — 1 reconcile por rajada,
# não um por evento de arrasto) e reconcilia quando:
#   * houve evento relevante / pedido de reload, ou
#   * passou RECONCILE_INTERVAL segundos (rede de segurança), ou
#   * uma instância que devia estar viva morreu (recuperação em ~1s).
while true; do
    # socat morto / socket nunca descoberto (arranque antes do compositor,
    # ou Hyprland reiniciado com signature novo)? tenta de novo a cada volta
    ensure_socat || true

    line=""
    read -r -t 1 line <&3 || true

    got_event=0
    case "$line" in
        fullscreen\>\>*|openwindow\>\>*|closewindow\>\>*|changefloatingmode\>\>*|monitoradded\>\>*|monitoraddedv2\>\>*|monitorremoved\>\>*|configreloaded\>\>*|workspace\>\>*)
            got_event=1 ;;
    esac
    # drena o resto da rajada (não faz 1 hyprctl por evento de arrasto)
    while read -r -t 0.01 _rest <&3; do
        case "$_rest" in
            fullscreen\>\>*|openwindow\>\>*|closewindow\>\>*|changefloatingmode\>\>*|monitoradded\>\>*|monitoraddedv2\>\>*|monitorremoved\>\>*|configreloaded\>\>*|workspace\>\>*)
                got_event=1 ;;
        esac
    done

    [[ -f "$REQUEST_FILE" ]] && { REQUEST_PENDING=1; rm -f "$REQUEST_FILE" 2>/dev/null || true; }

    need=0
    (( REQUEST_PENDING )) && need=1
    (( got_event )) && need=1

    printf -v _now '%(%s)T' -1
    if (( _now - LAST_RECONCILE >= RECONCILE_INTERVAL )); then
        need=1
    fi

    # Instância desejada morreu (ou nunca nasceu) -> reconciliar já,
    # sem esperar pelos 10s do intervalo periódico.
    if (( need == 0 )) && (( _now >= NEXT_ATTEMPT )) && instances_incomplete; then
        need=1
    fi

    if (( need )); then
        REQUEST_PENDING=0
        reconcile
    fi
done
