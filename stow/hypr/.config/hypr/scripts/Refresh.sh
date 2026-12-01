#!/usr/bin/env bash

# =========================================================
# REFRESH
# Waybar + Dock + Auto-Hide + Quickshell
# =========================================================


# =========================================================
# 0. LOCK (não correr dois Refresh em simultâneo)
# =========================================================
# Dois Refresh sobrepostos (ex.: trocar wallpaper + atalho / ThemeChanger
# + auto-change) matavam e lançavam waybars ao mesmo tempo. Como as duas
# barras partilham o mesmo ID D-Bus (fr.arouillard.waybar, hardcoded no
# waybar 0.13 — o -b NÃO isola), a nova instância abortava com SIGABRT em
# g_application_call_command_line e a barra "desaparecia do nada".
# NOTA: lock por diretório (mkdir atómico), NÃO por flock em fd — o fd era
# herdado pelos filhos (waybar, swaync, quickshell via nohup) e o lock
# nunca era libertado.
LOCK_DIR="$HOME/.cache/refresh-waybar.lockdir"
LOCK_MAX_AGE=600   # 10 min: um Refresh saudável nunca chega perto disto
mkdir -p "$HOME/.cache" 2>/dev/null || true
_lock_wait=0
while ! mkdir "$LOCK_DIR" 2>/dev/null; do
    # dono morreu sem limpar o lock? roubar já
    _owner=$(cat "$LOCK_DIR/pid" 2>/dev/null || true)
    if [[ -n "$_owner" ]] && ! kill -0 "$_owner" 2>/dev/null; then
        rm -rf "$LOCK_DIR" 2>/dev/null || true
        continue
    fi
    # lock sem dono: roubar só quando passarem LOCK_MAX_AGE (em vez de
    # 2 min, que deixava um Refresh lento ser roubado a meio e gerava
    # 2 clocks / 2 docks em simultâneo)
    if [ -n "$(find "$LOCK_DIR" -maxdepth 0 -mmin +"$((LOCK_MAX_AGE / 60))" 2>/dev/null)" ]; then
        rm -rf "$LOCK_DIR" 2>/dev/null || true
        continue
    fi
    _lock_wait=$((_lock_wait + 1))
    if [ "$_lock_wait" -ge 900 ]; then
        exit 1
    fi
    sleep 0.1
done
echo "$$" > "$LOCK_DIR/pid" 2>/dev/null || true
trap '[ "$(cat "$LOCK_DIR/pid" 2>/dev/null)" = "$$" ] && rm -rf "$LOCK_DIR" 2>/dev/null; true' EXIT
rm -f "$HOME/.cache/refresh-waybar.lock" 2>/dev/null || true


# =========================================================
# PATHS
# =========================================================

SCRIPTSDIR="$HOME/.config/hypr/scripts"
UserScripts="$HOME/.config/hypr/UserScripts"

DOCK_CONFIG="$HOME/.config/waybar/dock-config"
DOCK_STYLE="$HOME/.config/waybar/dock-style.css"
# ÚNICO controller da dock (o binário Rust `waybar_auto_hide` concorria
# com este e mandava SIGUSR/SIGUSR2 à dock — 221 coredumps do waybar).
AUTO_HIDE="$HOME/.config/hypr/scripts/waybar_auto_hide.py"
AUTO_HIDE_LOG="$HOME/.cache/waybar_auto_hide.log"


# =========================================================
# FUNCTIONS
# =========================================================

file_exists() {
    [ -e "$1" ]
}

# spawn: lança um processo DESANEXADO da sessão/shell chamadora.
# `nohup`+`disown` protege contra SIGHUP, mas o processo continua no MESMO
# process group: qualquer `kill -- -pgid` (fecho de terminal, timeout de
# ferramenta, `pkill -g`) leva as barras todas de uma vez. `setsid -f`
# põe cada um na sua própria sessão — foi exactamente assim que as
# barras desapareceram de uma só vez numa execução testada.
SETSID="$(command -v setsid 2>/dev/null || true)"
spawn() {
    if [ -n "$SETSID" ]; then
        "$SETSID" -f nohup "$@" >/dev/null 2>&1 &
    else
        nohup "$@" >/dev/null 2>&1 &
    fi
    disown 2>/dev/null || true
}

# spawn com log (o controller da dock escreve em ficheiro)
spawn_logged() {
    local _log="$1"; shift
    if [ -n "$SETSID" ]; then
        "$SETSID" -f nohup "$@" >>"$_log" 2>&1 &
    else
        nohup "$@" >>"$_log" 2>&1 &
    fi
    disown 2>/dev/null || true
}



# =========================================================
# 1. AWWW (nativo, ex-swww)
# =========================================================
# `awww query` é autoritativo: evita lançar um 2º daemon quando o socket
# já está ocupado (esse 2º daemon faz unwrap()->panic->SIGABRT, era o PID 4562).
# Não usar --format xrgb (legado, default atual é argb).

ensure_awww() {
    if awww query >/dev/null 2>&1; then
        return 0
    fi
    if ! pidof awww-daemon >/dev/null 2>&1; then
                spawn awww-daemon
    fi
    for _ in {1..20}; do
        awww query >/dev/null 2>&1 && return 0
        sleep 0.1
    done
    return 0
}

ensure_awww


# Espera PIDs específicos morrerem (não "qualquer waybar": a dock tem de
# sobreviver enquanto a principal morre, e vice-versa).
wait_for_pids() {
    local tries="${1:-30}"
    shift
    local i
    for ((i = 0; i < tries; i++)); do
        local alive=0
        local _p
        for _p in "$@"; do
            if [[ -n "${_p:-}" && -d "/proc/$_p" ]]; then
                alive=1
                break
            fi
        done
        ((alive == 0)) && return 0
        sleep 0.05
    done
    local _p
    for _p in "$@"; do
        [[ -n "${_p:-}" && -d "/proc/$_p" ]] && kill -KILL "$_p" 2>/dev/null || true
    done
    sleep 0.3
    return 0
}


# PIDs cujo /proc/<pid>/cmdline casa com um padrão (pgrep -f já lê a
# cmdline inteira; pgrep -x NÃO serve: o comm é truncado a 15 chars e
# `waybar_auto_hide` aparece como `waybar_auto_hid`, por isso os waits
# antigos nunca casavam).
list_pids() {
    pgrep -f -- "$1" 2>/dev/null || true
}


# Para um conjunto de PIDs com espera real (nunca kill às cegas).
# $1 = tentativas de 100ms, resto = PIDs
stop_wait() {
    local tries="${1:-40}" ; shift
    (( $# == 0 )) && return 0
    kill -TERM "$@" 2>/dev/null || true
    wait_for_pids "$tries" "$@"
    return 0
}


# Mata os DOIS controllers da dock (binário Rust e .py) e espera.
# Fazer só `pkill -f waybar_auto_hide` apanhava ambos, mas sem espera o
# --light lançava a dock por cima de uma dock a ser morta (race D-Bus).
stop_dock_controllers() {
    local pids
    pids=$(list_pids 'waybar_auto_hide')
    if [[ -n "$pids" ]]; then
        # shellcheck disable=SC2086
        stop_wait 40 $pids
        pkill -f 'waybar_auto_hide' 2>/dev/null || true
    fi
}


# Espera que NENHUMA waybar continue viva (após os stop_wait).
#
# CORREÇÃO: o critério original era o nome D-Bus fr.arouillard.waybar.
# Nesta build (waybar 0.13 sem patch) esse nome nunca tem dono —
# `gdbus GetNameOwner` devolve NameHasNoOwner — e o verbo
# `busctl get-name-owner` nem existe no systemd 257
# ("Unknown command verb"). Por isso os waits antigos nunca esperavam
# nada (o `|| break` saía logo) ou corriam os 50 x 0.1s sem motivo
# (~5s por chamada, 16s por Refresh). O processo real é o critério.
wait_waybars_dead() {
    local _i
    for _i in {1..40}; do
        pgrep -x waybar >/dev/null 2>&1 || return 0
        sleep 0.1
    done
    return 0
}


# ---------------------------------------------------------------------
# GLAVA — pedir ao watcher (única autoridade), nunca lançar daqui.
# Escreve o pedido em ficheiro (sobrevive a watcher ainda a subir) e
# acorda-o com SIGUSR1 (compatibilidade; agora é tratado em ≤1s).
# ---------------------------------------------------------------------
request_glava() {
    command -v glava >/dev/null 2>&1 || return 0
    command -v systemctl >/dev/null 2>&1 || return 0
    # start idempotente: arranca o watcher se estiver morto
    systemctl --user start glava-watcher.service >/dev/null 2>&1 || true

    local pid
    pid=$(systemctl --user show -p MainPID --value glava-watcher.service 2>/dev/null || true)
    [[ -z "$pid" || "$pid" == "0" ]] && return 0

    # ficheiro de pedido primeiro: se o SIGUSR1 cair na janela em que o
    # processo ainda está a montar o FIFO, o poll de 1s apanha-o na mesma
    printf '%s' "$$" > "$HOME/.cache/glava-watcher.request" 2>/dev/null || true
    kill -USR1 "$pid" 2>/dev/null || true
    return 0
}


# ---------------------------------------------------------------------
# LAUNCHERS (singleton): só lançam se não existirem, e espera real pelo
# processo ter nascido antes de passarem à frente.
# ---------------------------------------------------------------------
# Espera a dock acabada de lançar estar viva. É o pré-requisito da
# sequência dock -> main -> clock: lançar duas waybar ao mesmo tempo é o
# que gerava o SIGABRT (partilham o mesmo ID no waybar 0.13).
# NOTA: o critério antigo era "o nome fr.arouillard.waybar foi reclamado",
# mas esse nome não tem dono nesta build e `busctl get-name-owner` nem é
# verbo válido no systemd 257 — o ciclo só corria os 50 × 0.1s e saía.
wait_pattern_alive() {
    local pat="$1"
    local tries="${2:-30}"
    local _i
    for ((_i = 0; _i < tries; _i++)); do
        pgrep -f "$pat" >/dev/null 2>&1 && return 0
        sleep 0.05
    done
    return 1
}

wait_dock_alive() {
    wait_pattern_alive 'waybar.*dock-config' 30
}

launch_dock() {
    pgrep -f 'waybar.*dock-config' >/dev/null 2>&1 && return 0
    spawn waybar -b dock -c "$DOCK_CONFIG" -s "$DOCK_STYLE"
    wait_dock_alive
}

launch_main_bar() {
    pgrep -f 'waybar.*-b main' >/dev/null 2>&1 && return 0
    spawn waybar -b main
    if ! wait_pattern_alive 'waybar.*-b main' 30; then
        spawn waybar -b main
        wait_pattern_alive 'waybar.*-b main' 30 || true
    fi
}

launch_clock_bar() {
    pgrep -f 'waybar.*-b clock' >/dev/null 2>&1 && return 0
    spawn waybar -b clock -c "$HOME/.config/waybar/clock-config" -s "$HOME/.config/waybar/clock-style.css"
    if ! wait_pattern_alive 'waybar.*-b clock' 30; then
        spawn waybar -b clock -c "$HOME/.config/waybar/clock-config" -s "$HOME/.config/waybar/clock-style.css"
        wait_pattern_alive 'waybar.*-b clock' 30 || true
    fi
}


# Modern Clock — UMA instância, sempre.
# O bug era: `pkill` + lançar imediato sem esperar a morte da anterior
# (a antiga ainda estava viva -> duas), e o pkill ficava DENTRO do bloco
# `if waylandar` (sem waylandar não havia re-snapshot -> acumulavam).
# Uso: launch_modern_clock          -> só arranca se estiver morto
#      launch_modern_clock restart  -> para-à-espera e relança (cores novas)
launch_modern_clock() {
    command -v quickshell >/dev/null 2>&1 || return 0
    [ -d "$HOME/.config/quickshell/modern-clock" ] || return 0
    local mode="${1:-ensure}" pids
    pids=$(list_pids 'quickshell.*modern-clock')
    if [[ "$mode" == "restart" && -n "$pids" ]]; then
        # shellcheck disable=SC2086
        stop_wait 60 $pids
        sleep 0.3
    fi
    if pgrep -f 'quickshell -p.*modern-clock' >/dev/null 2>&1; then
        return 0
    fi
        spawn quickshell -p "$HOME/.config/quickshell/modern-clock"
    sleep 1
}


# Workspace 10 dashboard — UMA instância.
# Path configurável com WS10_DASHBOARD_DIR; por omissão usa o pacote stow.
launch_ws10_dashboard() {
    command -v quickshell >/dev/null 2>&1 || return 0
    local dash_src="${WS10_DASHBOARD_DIR:-$HOME/.config/quickshell/ws10-dashboard}/src"
    [ -d "$dash_src" ] || return 0
    local mode="${1:-ensure}" pids
    pids=$(list_pids 'quickshell.*ws10-dashboard')
    if [[ "$mode" == "restart" && -n "$pids" ]]; then
        # shellcheck disable=SC2086
        stop_wait 60 $pids
        sleep 0.3
    fi
    if pgrep -f 'quickshell.*ws10-dashboard' >/dev/null 2>&1; then
        return 0
    fi
    spawn quickshell -p "$dash_src"
    sleep 1
}


# Controller da dock — UMA instância.
launch_auto_hide() {
    local pids
    pids=$(list_pids 'waybar_auto_hide')
    # já corre? deixar (o .py é singleton com lock próprio)
    if [[ -n "$pids" ]]; then
        return 0
    fi
    if file_exists "$AUTO_HIDE"; then
        spawn_logged "$AUTO_HIDE_LOG" python3 "$AUTO_HIDE" --side bottom
    fi
}


# =========================================================
# MODO LIGHT — troca de wallpaper (rápido, sem matar nada)
# =========================================================
# Uso: Refresh.sh --light (default: --full, para não quebrar os
# chamadores antigos). As cores já foram regeneradas pelo WallustSwww.sh
# no chamador e a Waybar aplica-as SOZINHA (auto-reload do CSS, provado
# em teste). Só o Glava reinicia (~1s, lê cores ao arrancar); swaync via
# reload, widgets quickshell seguem wallust sozinhos (FileView
# watchChanges). Barras mortas relançam em sequência (dock->main->clock);
# vivas não se tocam: mesmo o SIGUSR2 direcionado as derrubou em teste.
# Aceita --light e light (chamadores usam --light)
if [[ "${1:-full}" == "light" || "${1:-full}" == "--light" ]]; then

    # 0. Controllers da dock PRIMEIRO: se ficarem vivos enquanto a dock é
    #    morta, o controller relança-a em cima do relançamento do Refresh
    #    (race que derrubava a dock a meio do swap de cores).
    stop_dock_controllers

    # Waybar NÃO recarrega CSS sozinho (SIGUSR2 derruba as barras).
    # Como --light é chamado APÓS o WallustSwww.sh atualizar as cores,
    # devemos reiniciar as barras em sequência (dock -> main -> clock)
    # para que peguem as novas cores. Ordem: dock (dona do D-Bus) -> main -> clock.

    # 1. Dock (dona do nome D-Bus fr.arouillard.waybar)
    stop_wait 40 $(list_pids 'waybar.*dock-config')
    launch_dock

    # 2. Principal
    stop_wait 40 $(list_pids 'waybar.*-b main')
    launch_main_bar

    # 3. Relógio (overlay)
    stop_wait 40 $(list_pids 'waybar.*-b clock')
    launch_clock_bar

    # 4. Controller da dock (ÚNICA instância; vê a geometria das janelas)
    launch_auto_hide

    # Swaync: reload config + CSS, ou arranque se morto
    if pgrep -x swaync >/dev/null 2>&1; then
        swaync-client --reload-config >/dev/null 2>&1 || true
        swaync-client --reload-css >/dev/null 2>&1 || true
    else
        spawn swaync
    fi

    # Widgets quickshell: seguem wallust sozinhos, mas se morreram
    # (ex. pkill antigo) ficavam mortos para sempre — relança em falta.
    if command -v qs >/dev/null 2>&1 && [ -d "$HOME/.config/quickshell/couple" ] \
        && ! pgrep -f "qs.*couple" >/dev/null 2>&1; then
                spawn qs -p "$HOME/.config/quickshell/couple"
    fi
    if [ -d "$HOME/waylandar" ] \
        && ! pgrep -f "quickshell.*frontend/widget.qml" >/dev/null 2>&1; then
        (
            cd "$HOME/waylandar" || exit 0
                        spawn quickshell -n -p frontend/widget.qml
        )
    fi
    # Modern Clock: segue wallust sozinho, mas relança se morreu
    launch_modern_clock
    launch_ws10_dashboard

    # Borda do fastfetch com as cores novas (em background para não bloquear UI)
    if file_exists "$HOME/.config/fastfetch/update_borda.sh"; then
        bash "$HOME/.config/fastfetch/update_borda.sh" >/dev/null 2>&1 &
    fi

    # Glava: pedir AO WATCHER (única autoridade). Nunca lançar Glava.sh
    # daqui — é o que criava dois lançadores a competir pelo processo.
    request_glava

    # Verificação final (igual ao modo full)
    if ! pgrep -f "waybar.*-b main" >/dev/null 2>&1; then
        notify-send -u critical "Waybar" "A barra superior não arrancou — a correr Refresh de novo" 2>/dev/null || true
    fi
    if ! pgrep -f "waybar.*-b clock" >/dev/null 2>&1; then
        notify-send -u critical "Waybar" "O overlay do relógio não arrancou — a correr Refresh de novo" 2>/dev/null || true
    fi

    exit 0
fi


# =========================================================
# 2. PARAR COMPONENTES ANTIGOS
# =========================================================

# Waybars: MATAR EM SEQUÊNCIA, nunca as duas ao mesmo tempo.
# Testado: `pkill -x waybar` simultâneo faz a principal abortar com SIGABRT
# em g_application_call_command_line (partilham o GApplication ID no D-Bus
# e o teardown simultâneo gera a asserção). Mortas uma de cada vez com
# espera real, ambas saem limpas.
# Ordem: principal primeiro (é a complexa: hyprland IPC, mpris, cava),
# depois a dock (simples). O auto-hide morre antes de tudo porque observa a dock.
# Controllers da dock PRIMEIRO. `pgrep -x waybar_auto_hide` nunca casava
# (comm truncado para `waybar_auto_hid`), por isso o kill-and-wait antigo
# era no-op e os dois controllers continuavam vivos a lutar pela dock.
stop_dock_controllers

# Classificar instâncias pela cmdline: main (-b main), clock (-b clock),
# dock (dock-config). Matar UMA DE CADA VEZ com espera real: teardowns
# simultâneos disparam SIGABRT em g_application_call_command_line
# (ID D-Bus partilhado no waybar 0.13).
# shellcheck disable=SC2207
waybar_pids=($(pgrep -x waybar 2>/dev/null || true))
real_main=()
real_clock=()
for _pid in ${waybar_pids[@]+"${waybar_pids[@]}"}; do
    _cmd=$(tr '\0' ' ' < "/proc/$_pid/cmdline" 2>/dev/null || true)
    if [[ "$_cmd" == *"clock-config"* ]]; then
        real_clock+=("$_pid")
    elif [[ "$_cmd" != *"dock-config"* ]]; then
        real_main+=("$_pid")
    fi
done
# Ordem: relógio primeiro (é o mais simples), depois a principal
# (complexa: hyprland IPC, mpris, cava), e a dock por último.
if (( ${#real_clock[@]} > 0 )); then
    kill -TERM "${real_clock[@]}" 2>/dev/null || true
    wait_for_pids 40 "${real_clock[@]}"
fi
if (( ${#real_main[@]} > 0 )); then
    kill -TERM "${real_main[@]}" 2>/dev/null || true
    wait_for_pids 40 "${real_main[@]}"
fi
# Só agora a dock, sozinha: teardown limpo, sem asserção D-Bus
# shellcheck disable=SC2207
dock_pids=($(pgrep -x waybar 2>/dev/null || true))
if (( ${#dock_pids[@]} > 0 )); then
    kill -TERM "${dock_pids[@]}" 2>/dev/null || true
    wait_for_pids 40 "${dock_pids[@]}"
fi

# Garantir que NENHUMA waybar sobrou antes de lançar instâncias novas.
# (O critério antigo era o nome fr.arouillard.waybar, que nesta build não
# tem dono — o ciclo `busctl ... || break` saía logo à 1ª volta e não
# garantia nada. O processo é o que existe de facto.)
wait_waybars_dead

# Outros componentes — todos com espera real: um kill sem espera seguido
# de um launch no mesmo script = duas instâncias na janela de transição.
stop_wait 30 $(list_pids '^swaync( |$)')
stop_wait 20 $(list_pids '^rofi( |$)')
stop_wait 20 $(list_pids '^ags( |$)')
stop_wait 40 $(list_pids 'qs -p ')


# =========================================================
# 3. DAR TEMPO AO HYPRLAND
# =========================================================

sleep 0.5


# =========================================================
# 4/5. DOCK (PRIMEIRA, já com espera de D-Bus real)
# =========================================================
#
# IMPORTANTE:
# A dock vem PRIMEIRO. launch_dock() espera que o nome
# fr.arouillard.waybar esteja LIVRE (a versão antiga só fazia fork:
# lançava por cima de um bus ainda ocupado -> SIGABRT).
#

launch_dock


# =========================================================
# 7. WAYBAR PRINCIPAL (BARRA PRIMEIRO)
# =========================================================
#
# A barra volta LOGO após os kills: é o elemento central do ecrã e
# era a última a aparecer. A Waybar principal só entra DEPOIS da dock
# estar registada no D-Bus (dona de fr.arouillard.waybar). Lançar as
# duas ao mesmo tempo era o que provocava o abort em
# g_application_call_command_line.
#
# NOTA: o controller da dock só arranca DEPOIS das três barras
# (secção 7d) — se ele subisse aqui, podia matar a dock acabada de
# lançar enquanto a principal ainda à espera do nome D-Bus.
#

sleep 0.5

launch_main_bar


# =========================================================
# 7b. OVERLAY DO RELÓGIO (centro exato do ecrã)
# =========================================================
#
# Barra full-width transparente com UM módulo no centro: fica no
# centro exato por construção (a principal sozinha não centra bem
# com os lados desequilibrados). Lançada em sequência como as
# outras (D-Bus partilhado). exclusive:false + passthrough:true:
# não reserva espaço nem rouba cliques fora da pill.
#

# A principal primeiro (é a complexa); o relógio só depois dela estável
sleep 0.5
if pgrep -f "waybar.*-b main" >/dev/null 2>&1; then
    launch_clock_bar
fi

# (o relógio tem o seu próprio retry dentro de launch_clock_bar)


# =========================================================
# 7d. CONTROLLER DA DOCK (ÚLTIMO — só com as barras todas de pé)
# =========================================================
#
# É o .py (geometria das janelas + zona de reveal), nunca o binário Rust
# `waybar_auto_hide` — esse mandava SIGUSR/SIGUSR2 à dock e derrubava o
# waybar (221 coredumps). Chega depois das barras para não entrar em
# conflito com o arranque D-Bus.
#

launch_auto_hide


# =========================================================
# 7c. SWAYNC (daemon, invisível: não faz esperar nada visual)
# =========================================================

spawn swaync


# =========================================================
# 8. QUICKSHELL (couple) — singleton
# =========================================================

if command -v qs >/dev/null 2>&1 && [ -d "$HOME/.config/quickshell/couple" ] \
    && ! pgrep -f 'qs -p .*/quickshell/couple' >/dev/null 2>&1; then
        spawn qs -p "$HOME/.config/quickshell/couple"
fi


# =========================================================
# 9. WAYLANDAR
# =========================================================

if [ -d "$HOME/waylandar" ]; then

    # Matar o widget antigo ANTES de lançar o novo. Sem isto, cada Refresh
    # (ex.: trocar wallpaper) empilhava mais um vidro idêntico no canto
    # inferior esquerdo e o texto parecia "duplicado".
    # shellcheck disable=SC2207
    old_widgets=($(pgrep -f "quickshell.*frontend/widget.qml" 2>/dev/null || true))
    if (( ${#old_widgets[@]} > 0 )); then
        kill -TERM "${old_widgets[@]}" 2>/dev/null || true
        wait_for_pids 40 "${old_widgets[@]}"
    fi

    (
        cd "$HOME/waylandar" || exit 0

        spawn quickshell -n -p frontend/widget.qml
    )

fi


# =========================================================
# 9b. MODERN CLOCK (sempre, FORA do if waylandar)
# =========================================================
# Estava DENTRO do bloco acima: sem $HOME/waylandar não havia
# re-snapshot e o `pkill` ficava sem relanço -> podiam acumular.
# Aqui corre em TODOS os Refresh, com paragem-à-espera (a versão antiga
# matava e relançava sem esperar -> 2 instâncias durante a janela).

launch_modern_clock restart
launch_ws10_dashboard restart


# =========================================================
# 10. GLAVA — pedir ao watcher (NUNCA lançar daqui)
# =========================================================
#
# As cores (bars.glsl) já foram regeneradas pelo WallustSwww.sh no
# chamador. Quem decide quando reiniciar é o GlavaFullscreenWatcher.sh
# (única autoridade, corre via systemd com Restart=always).
#
# Porquê não `bash Glava.sh` aqui: era o segundo lançador. Em simultâneo
# com o watcher criava instâncias duplicadas, e como o Refresh corre com
# DISPLAY mas o serviço não, os dois caminhos não faziam o mesmo — era a
# "às vezes não abre". Um único caminho (watcher + ensure_display) elimina
# a divergência.
#

request_glava


# (Waybar principal + overlay do relógio + swaync mudados para a
# secção 7/7b/7c, logo após a dock: a barra volta primeiro.)


# =========================================================
# 11. FASTFETCH
# =========================================================

rm -rf "$HOME/.cache/fastfetch/"*


# =========================================================
# 12. ATUALIZAR BORDA DO FASTFETCH
# =========================================================

if file_exists "$HOME/.config/fastfetch/update_borda.sh"; then

    bash "$HOME/.config/fastfetch/update_borda.sh"

fi


# =========================================================
# 13. RAINBOW BORDERS
# =========================================================

if file_exists "${UserScripts}/RainbowBorders.sh"; then

    spawn bash "${UserScripts}/RainbowBorders.sh"

fi


# =========================================================
# DONE — verificação final
# =========================================================

if ! pgrep -f "waybar.*-b main" >/dev/null 2>&1; then
    notify-send -u critical "Waybar" "A barra superior não arrancou — a correr Refresh de novo" 2>/dev/null || true
fi

if ! pgrep -f "waybar.*-b clock" >/dev/null 2>&1; then
    notify-send -u critical "Waybar" "O overlay do relógio não arrancou — a correr Refresh de novo" 2>/dev/null || true
fi

exit 0
