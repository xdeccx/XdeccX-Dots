#!/usr/bin/env python3
"""Coloca uma janela GLava exatamente na área lógica do monitor alvo.

PORQUE É QUE ISTO EXISTE
------------------------
O Hyprland entrega coordenadas lógicas (x/y do monitor, largura = width/scale),
mas o glava é um cliente X11/XWayland e a `setgeometry` dele fala no espaço de
coordenadas do X root — que NÃO é o mesmo que o layout lógico do Hyprland.

Neste sistema:
    X root (xdpyinfo) = 3840x1080  (soma das larguras FÍSICAS: 1920+1920)
    layout lógico     = 2560..5760 (HDMI 1920 + eDP 1280 = 3200)
    => existe um offset constante (640 = 1920*(1-1/1.5)) entre as duas spaces.

Comportamento medido neste sistema (Hyprland 0.55.2):
    * no momento do `map`, o Hyprland REESCREVE a posição X11 da janela com
      uma regra própria e imprevisível — por isso os valores pedidos em
      `setgeometry` não sobrevivem ao arranque;
    * depois de mapeada, um `XConfigureWindow` do cliente é aplicado com
      `posicao_hyprland = posicao_X11 + offset`, com inclinação 1.

Logo a posição certa obtém-se por REALIMENTAÇÃO: medir `hyprctl clients -j`,
calcar o delta e mover a janela X11 até coincidir. Com inclinação 1 bastam
1-2 iterações e não é preciso assumir valor nenhum de offset (funciona com
qualquer layout, qualquer escala, qualquer número de monitores).

Uso: GlavaPlace.py <titulo> <x> <y> <largura> <altura>
     (valores em coordenadas lógicas do Hyprland)

Códigos de saída: 0 = posicionada/sem desvio, 1 = falhou, 2 = sem python-xlib.
"""

import json
import subprocess
import sys
import time

try:
    import Xlib.display
except Exception:  # pragma: no cover - dependência opcional
    print("GlavaPlace: python-xlib indisponivel", file=sys.stderr)
    sys.exit(2)

TITLE_PREFIX = "GLava:"
MAX_ATTEMPTS = 6
SETTLE = 0.25


def hypr_clients():
    try:
        out = subprocess.run(["hyprctl", "clients", "-j"],
                             capture_output=True, text=True, timeout=3)
        if out.returncode != 0:
            return None
        return json.loads(out.stdout or "[]")
    except Exception:
        return None


def find_window(d, title):
    """Procura a janela top-level pelo WM_NAME."""
    root = d.screen().root
    stack = [root]
    seen = 0
    while stack and seen < 5000:
        node = stack.pop()
        try:
            children = node.query_tree().children
        except Exception:
            continue
        for w in children:
            seen += 1
            try:
                name = w.get_wm_name()
            except Exception:
                name = None
            if isinstance(name, bytes):
                try:
                    name = name.decode("utf-8", "replace")
                except Exception:
                    name = None
            if name == title:
                return w
            stack.append(w)
    return None


def client_for(title):
    clients = hypr_clients()
    if not clients:
        return None
    for c in clients:
        if c.get("title") == title:
            return c
    return None


def main(argv):
    if len(argv) != 6:
        print(__doc__)
        return 1

    title = argv[1]
    try:
        want_x = int(round(float(argv[2])))
        want_y = int(round(float(argv[3])))
        want_w = int(round(float(argv[4])))
        want_h = int(round(float(argv[5])))
    except ValueError:
        print("GlavaPlace: geometria invalida", file=sys.stderr)
        return 1

    d = Xlib.display.Display()

    win = None
    for _ in range(30):
        win = find_window(d, title)
        if win is not None:
            break
        time.sleep(0.1)
    if win is None:
        print(f"GlavaPlace: janela '{title}' nao encontrada no X", file=sys.stderr)
        return 1

    for attempt in range(MAX_ATTEMPTS):
        me = client_for(title)
        if me is None:
            time.sleep(SETTLE)
            continue

        at = me.get("at") or [0, 0]
        size = me.get("size") or [0, 0]
        dx = want_x - at[0]
        dy = want_y - at[1]

        # largura/altura: 1 X11 px == 1 px lógico (medido em scale 1.0 e 1.5)
        need_resize = (size[0] != want_w) or (size[1] != want_h)

        if dx == 0 and dy == 0 and not need_resize:
            return 0

        try:
            g = win.get_geometry()
        except Exception as exc:
            print(f"GlavaPlace: get_geometry falhou: {exc}", file=sys.stderr)
            return 1

        new_x = g.x + dx
        new_y = g.y + dy
        new_w = want_w if need_resize else g.width
        new_h = want_h if need_resize else g.height
        try:
            win.configure(x=new_x, y=new_y,
                          width=max(1, new_w), height=max(1, new_h))
            d.sync()
        except Exception as exc:
            print(f"GlavaPlace: configure falhou: {exc}", file=sys.stderr)
            return 1

        time.sleep(SETTLE)

    me = client_for(title)
    if me is not None:
        at = me.get("at") or [0, 0]
        size = me.get("size") or [0, 0]
        if at == [want_x, want_y] and size == [want_w, want_h]:
            return 0
        print(f"GlavaPlace: '{title}' nao chegou a {want_x},{want_y} "
              f"{want_w}x{want_h} (ficou em {at} {size})",
              file=sys.stderr)
    else:
        print(f"GlavaPlace: '{title}' deixou de aparecer em hyprctl",
              file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
