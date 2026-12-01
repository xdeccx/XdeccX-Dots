#!/bin/bash
# Toggle da dashboard Waylandar (SUPER+C).
# Fecha com espera real em vez de pkill cego: sem isto, carregar duas vezes
# seguidas podia matar a instância nova que ainda estava a arrancar.

PATTERN="quickshell.*frontend/dashboard.qml"

if pgrep -f "$PATTERN" > /dev/null; then
    pkill -TERM -f "$PATTERN" 2>/dev/null || true
    for _ in {1..30}; do
        pgrep -f "$PATTERN" > /dev/null || break
        sleep 0.1
    done
    # Teimosa? KILL garantido antes de sair.
    pkill -KILL -f "$PATTERN" 2>/dev/null || true
else
    cd "$HOME/waylandar" || exit 0
    # -n: se uma instância sobreviveu à espera, não empilha outra por cima.
    quickshell -n -p frontend/dashboard.qml &
fi
