#!/usr/bin/env python3
"""
Waybar dock — intelligent hide (start/stop da instância dock).

ÚNICA autoridade da dock (junto com o Refresh.sh, que a lança uma vez).
Substitui:
  * `waybar_auto_hide` (binário Rust) — mandava SIGUSR/SIGUSR2 à dock e
    derrubava o waybar (221 coredumps); já não é lançado por ninguém.
  * a versão anterior deste ficheiro — só olhava para o rato, matava/lançava
    a dock por baixo do Refresh.sh (race D-Bus) e tinha 3 funções duplicadas.

Regras (em ordem):
  1. GEOMETRIA: se alguma janela sobrepõe a faixa da dock num dos monitores,
     a dock esconde (nunca fica por baixo de uma janela).
  2. REVEAL: estando escondida por sobreposição, o cursor a entrar na zona
     de 8px no fundo de qualquer monitor mostra-a em cima (histerese: sai
     só quando o cursor sobe dos 80px).
  3. Sem sobreposição -> visível, independentemente do rato.

Nada de forks: todo o IPC vai por sockets do Hyprland (.socket.sock para
consultas, .socket2.sock para eventos) e a leitura de processos é feita
diretamente em /proc. Sem `hyprctl`, sem `pgrep`, sem `pkill`.
"""

import argparse
import errno
import fcntl
import os
import signal
import socket
import sys
import time

HOME = os.path.expanduser("~")
CACHE = os.path.join(HOME, ".cache")
LOCK_PATH = os.path.join(CACHE, "waybar_auto_hide.lock")
REFRESH_LOCK_DIR = os.path.join(CACHE, "refresh-waybar.lockdir")
DOCK_CONFIG = os.path.join(HOME, ".config/waybar/dock-config")
DOCK_STYLE = os.path.join(HOME, ".config/waybar/dock-style.css")

REFRESH_LOCK_MAX_AGE = 600  # tem de casar com LOCK_MAX_AGE do Refresh.sh

# histerese da zona de reveal (px lógicos a partir do fundo do monitor)
REVEAL_ENTER = 8
REVEAL_LEAVE = 80

SHOW_DELAY = 0.30
HIDE_DELAY = 0.60
MIN_INTERVAL = 0.75   # separação mínima entre arranque/paragem da dock

TICK = 0.10           # período do loop (cursor)
STRUCT_TTL = 0.50     # renovação de monitores/janelas/camadas


def log(msg):
    try:
        with open(os.path.join(CACHE, "waybar_auto_hide.log"), "a") as fh:
            fh.write("%s %s\n" % (time.strftime("%H:%M:%S"), msg))
    except Exception:
        pass


# ------------------------------------------------------------------
# /proc sem forks
# ------------------------------------------------------------------
def iter_pids():
    try:
        for name in os.listdir("/proc"):
            if name.isdigit():
                yield int(name)
    except OSError:
        return


def cmdline_of(pid):
    try:
        with open("/proc/%d/cmdline" % pid, "rb") as fh:
            return fh.read().replace(b"\0", b" ").decode("utf-8", "replace")
    except OSError:
        return ""


def pids_matching(pred):
    out = []
    for pid in iter_pids():
        cmd = cmdline_of(pid)
        if cmd and pred(cmd):
            out.append(pid)
    return out


def is_waybar_dock(cmd):
    # o comm é truncado a 15 chars, por isso NUNCA usar pgrep -x
    return "waybar" in cmd and "dock-config" in cmd


def pid_alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def refresh_lock_busy():
    """True se o Refresh.sh detém o lock (ele é que manda na dock)."""
    try:
        if not os.path.isdir(REFRESH_LOCK_DIR):
            return False
        raw = os.path.join(REFRESH_LOCK_DIR, "pid")
        try:
            with open(raw) as fh:
                pid = int(fh.read().strip())
        except (OSError, ValueError):
            # lock sem dono legível: só bloqueia se for recente
            try:
                return (time.time() - os.path.getmtime(REFRESH_LOCK_DIR)) < REFRESH_LOCK_MAX_AGE
            except OSError:
                return False
        if not pid_alive(pid):
            return False
        try:
            age = time.time() - os.path.getmtime(REFRESH_LOCK_DIR)
        except OSError:
            return False
        if age > REFRESH_LOCK_MAX_AGE:
            return False   # dono morreu sem limpar
        return True
    except Exception:
        return False


# ------------------------------------------------------------------
# Hyprland IPC
# ------------------------------------------------------------------
class Hypr:
    def __init__(self):
        self.sig = os.environ.get("HYPRLAND_INSTANCE_SIGNATURE", "")
        self.runtime = os.environ.get(
            "XDG_RUNTIME_DIR", "/run/user/%d" % os.getuid()
        )
        self.ev_sock = None
        self.ev_buf = b""
        self.discover()

    def _base_dir(self):
        if self.sig:
            path = os.path.join(self.runtime, "hypr", self.sig)
            if os.path.isdir(path):
                return path
        root = os.path.join(self.runtime, "hypr")
        newest, newest_t = None, -1.0
        try:
            for entry in os.listdir(root):
                cand = os.path.join(root, entry, ".socket2.sock")
                try:
                    st = os.stat(cand)
                except OSError:
                    continue
                if st.st_mtime > newest_t:
                    newest, newest_t = entry, st.st_mtime
        except OSError:
            return None
        if newest:
            self.sig = newest
            return os.path.join(root, newest)
        return None

    def discover(self):
        base = self._base_dir()
        self.sock_cmd = os.path.join(base, ".socket.sock") if base else None
        self.sock_evt = os.path.join(base, ".socket2.sock") if base else None
        if self.ev_sock is not None:
            try:
                self.ev_sock.close()
            except OSError:
                pass
            self.ev_sock = None
            self.ev_buf = b""
        if self.sock_evt:
            self._connect_events()

    def _connect_events(self):
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(1.0)
            s.connect(self.sock_evt)
            s.setblocking(False)
            self.ev_sock = s
            self.ev_buf = b""
            return True
        except OSError:
            self.ev_sock = None
            return False

    def query(self, cmd, timeout=0.6):
        """Uma consulta por ligação (o Hyprland fecha após responder).

        NUNCA acrescentar '\n': o compositor devolve `unknown request`.
        """
        if not self.sock_cmd:
            self.discover()
        if not self.sock_cmd:
            return None
        try:
            s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
            s.settimeout(timeout)
            s.connect(self.sock_cmd)
            s.sendall(cmd.encode())
            chunks = []
            while True:
                data = s.recv(65536)
                if not data:
                    break
                chunks.append(data)
            s.close()
            return b"".join(chunks).decode("utf-8", "replace")
        except OSError:
            return None

    def events(self):
        """Drena os eventos pendentes (devolve lista, vazia se nada)."""
        if self.ev_sock is None:
            if not self._connect_events():
                return []
        out = []
        try:
            while True:
                data = self.ev_sock.recv(65536)
                if not data:
                    raise OSError(errno.ECONNRESET, "eof")
                self.ev_buf += data
        except BlockingIOError:
            pass
        except OSError:
            try:
                self.ev_sock.close()
            except OSError:
                pass
            self.ev_sock = None
            self.ev_buf = b""
            return out
        while b"\n" in self.ev_buf:
            line, self.ev_buf = self.ev_buf.split(b"\n", 1)
            if line:
                out.append(line.decode("utf-8", "replace"))
        return out


# ------------------------------------------------------------------
# Geometria
# ------------------------------------------------------------------
STRUCT_EVENTS = (
    "openwindow", "closewindow", "movewindowv2", "movewindow",
    "changefloatingmode", "fullscreen", "workspace", "workspacev2",
    "monitoradded", "monitorremoved", "activespecial",
)


class Scene:
    """Faixa da dock por monitor + sobreposição por geometria."""

    def __init__(self, hypr, dock_height=64):
        self.hypr = hypr
        self.dock_height = float(dock_height)
        self.monitors = []
        self.overlap = False
        self.cursor = (0.0, 0.0)
        self.band_cache = {}   # monitor name -> (top, bottom) em coords globais
        self._next_struct = 0.0
        self._next_cursor = 0.0

    # -- leituras -------------------------------------------------
    @staticmethod
    def _loads(raw):
        import json
        try:
            return json.loads(raw)
        except Exception:
            return None

    def refresh_cursor(self):
        raw = self.hypr.query("j/cursorpos", timeout=0.3)
        if not raw:
            return
        raw = raw.strip()
        if raw.startswith("{"):
            # formato atual: {"x": 3503, "y": 598}
            import json
            try:
                obj = json.loads(raw)
                self.cursor = (float(obj["x"]), float(obj["y"]))
                return
            except Exception:
                return
        # formato legado: "x, y"
        parts = raw.replace(" ", "").split(",")
        if len(parts) == 2:
            try:
                self.cursor = (float(parts[0]), float(parts[1]))
            except ValueError:
                pass

    def refresh_structure(self, force=False):
        now = time.time()
        if not force and now < self._next_struct:
            return
        self._next_struct = now + STRUCT_TTL

        raw_mon = self.hypr.query("j/monitors", timeout=0.5)
        raw_cli = self.hypr.query("j/clients", timeout=0.5)
        raw_lay = self.hypr.query("j/layers", timeout=0.5)
        mons = self._loads(raw_mon) if raw_mon else None
        if not mons:
            return
        clis = self._loads(raw_cli) if raw_cli else []
        lays = self._loads(raw_lay) if raw_lay else None
        if clis is None:
            clis = []

        # faixas reais das camadas (a dock existe lá quando está visível)
        # formato: {"MONITOR": {"levels": {"0": [ {x,y,w,h,namespace} ]}}}
        bands = {}
        if isinstance(lays, dict):
            for mname, entry in lays.items():
                surfaces = None
                if isinstance(entry, dict) and "levels" in entry:
                    surfaces = []
                    for _lvl, group in entry["levels"].items():
                        if isinstance(group, list):
                            surfaces.extend(group)
                elif isinstance(entry, list):
                    surfaces = entry
                if not surfaces:
                    continue
                for surf in surfaces:
                    if not isinstance(surf, dict):
                        continue
                    ns = str(surf.get("namespace", ""))
                    if "waybar" not in ns:
                        continue
                    h = surf.get("h", 0)
                    if not h or h > 160:
                        continue
                    y = surf.get("y", 0)
                    bands.setdefault(mname, []).append((y, y + h))

        monitors = []
        for m in mons:
            scale = float(m.get("scale", 1.0)) or 1.0
            lx = float(m.get("x", 0))
            ly = float(m.get("y", 0))
            lw = float(m.get("width", 0)) / scale
            lh = float(m.get("height", 0)) / scale
            aw = (m.get("activeWorkspace") or {}).get("id")
            mname = m.get("name", "")
            monitors.append({
                "name": mname,
                "lx": lx, "ly": ly, "lw": lw, "lh": lh,
                "bottom": ly + lh,
                "workspace": aw,
            })

        # banda (topo,base) da dock neste monitor, em coords globais
        bands_now = {}
        for mon in monitors:
            mname = mon["name"]
            cand = []
            for (y0, y1) in bands.get(mname, []):
                # centro vertical da camada deve estar na metade de baixo
                if (y0 + y1) / 2.0 > mon["ly"] + mon["lh"] / 2.0:
                    cand.append((y0, y1))
            if cand:
                y0, y1 = max(cand, key=lambda t: t[0])   # a mais baixa
                bands_now[mname] = (y0, y1)
            else:
                prev = self.band_cache.get(mname)
                if prev:
                    bands_now[mname] = prev
                else:
                    h = self.dock_height
                    bands_now[mname] = (mon["bottom"] - h, mon["bottom"])
        self.band_cache = bands_now

        # sobreposição: alguma janela visível intersecta alguma banda
        overlap = False
        for c in clis:
            if not c.get("mapped", True):
                continue
            if c.get("hidden", False):
                continue
            ws = (c.get("workspace") or {}).get("id")
            at = c.get("at") or [0, 0]
            size = c.get("size") or [0, 0]
            cx0, cy0 = float(at[0]), float(at[1])
            cw, ch = float(size[0]), float(size[1])
            if cw <= 0 or ch <= 0:
                continue
            cx1, cy1 = cx0 + cw, cy0 + ch
            for mon in monitors:
                if ws is not None and mon["workspace"] is not None \
                        and ws != mon["workspace"]:
                    continue
                y0, y1 = bands_now.get(mon["name"], (mon["bottom"] - self.dock_height,
                                                     mon["bottom"]))
                # interseção horizontal: basta estar numa banda com o eixo X
                # dentro da largura do monitor
                if cx1 <= mon["lx"] or cx0 >= mon["lx"] + mon["lw"]:
                    continue
                if cy1 > y0 and cy0 < y1:
                    overlap = True
                    break
            if overlap:
                break

        self.monitors = monitors
        self.overlap = overlap

    # -- zona de reveal --------------------------------------------
    def cursor_in_reveal(self, distance):
        """True se o cursor está a `distance` px do fundo de algum monitor."""
        cx, cy = self.cursor
        for mon in self.monitors:
            if mon["lx"] <= cx <= mon["lx"] + mon["lw"]:
                if 0 <= mon["bottom"] - cy <= distance:
                    return True
        return False

    def wanted_visible(self, override_active):
        if not self.overlap:
            return True
        limit = REVEAL_LEAVE if override_active else REVEAL_ENTER
        return self.cursor_in_reveal(limit)


# ------------------------------------------------------------------
# Dock (start/stop da instância waybar)
# ------------------------------------------------------------------
class Dock:
    def __init__(self, dry_run=False):
        self.dry_run = dry_run
        self.visible = bool(self.pids())

    def pids(self):
        return pids_matching(is_waybar_dock)

    def start(self):
        if self.pids():
            return True
        # o Refresh.sh é que manda enquanto o lock dele estiver ativo
        if refresh_lock_busy():
            return False
        if self.dry_run:
            log("dry-run: queria ligar a dock")
            return True
        pid = os.fork()
        if pid == 0:
            # double-fork: o waybar fica órfão do daemon (sem zombies) e
            # não herda o fd do lock do singleton
            try:
                if os.fork() > 0:
                    os._exit(0)
            except OSError:
                os._exit(1)
            try:
                os.setsid()
                devnull = os.open(os.devnull, os.O_RDWR)
                os.dup2(devnull, 0)
                os.dup2(devnull, 1)
                os.dup2(devnull, 2)
                os.execvp("waybar", [
                    "waybar", "-b", "dock",
                    "-c", DOCK_CONFIG, "-s", DOCK_STYLE,
                ])
            except Exception:
                os._exit(127)
        os.waitpid(pid, 0)   # reap do processo intermédio

        # Espera o /proc refletir o arranque: sem isto `visible` ficava
        # False a meio do fork e o passo seguinte tentava matar uma dock
        # que ainda estava a nascer.
        deadline = time.time() + 3.0
        while time.time() < deadline:
            if self.pids():
                self.visible = True
                log("dock start")
                return True
            time.sleep(0.05)
        log("dock start: não detetada em 3s")
        return False

    def stop(self):
        pids = self.pids()
        if not pids:
            self.visible = False
            return True
        if refresh_lock_busy():
            return False
        if self.dry_run:
            log("dry-run: queria desligar a dock")
            return True
        for pid in pids:
            try:
                os.kill(pid, signal.SIGTERM)
            except OSError:
                pass
        # espera com prazo (sem forks): dá ao waybar um teardown limpo
        deadline = time.time() + 4.0
        while time.time() < deadline:
            if not self.pids():
                break
            time.sleep(0.1)
        for pid in self.pids():
            try:
                os.kill(pid, signal.SIGKILL)
            except OSError:
                pass
        time.sleep(0.3)
        self.visible = not self.pids()
        log("dock stop")
        return True


# ------------------------------------------------------------------
# Estado / timers
# ------------------------------------------------------------------
class Controller:
    def __init__(self, args):
        self.args = args
        self.hypr = Hypr()
        self.scene = Scene(self.hypr, dock_height=args.height)
        self.dock = Dock(dry_run=getattr(args, "dry_run", False))
        self.visible = bool(self.dock.pids())
        self.override = False
        self.pending = None      # "show" | "hide" | None
        self.pending_since = 0.0
        self.last_op = 0.0
        # estado inicial real (evita um "show" ou "hide" errado no 1º tick)
        self.needs_struct = False
        self.scene.refresh_structure(force=True)
        self.scene.refresh_cursor()

    def run(self):
        log("controller up (visible=%s)" % self.visible)
        while True:
            self.step()
            time.sleep(TICK)

    def step(self):
        # eventos do compositor
        evs = self.hypr.events()
        for ev in evs:
            head = ev.split(">>", 1)[0]
            if head in STRUCT_EVENTS:
                self.needs_struct = True
        if not evs and self.hypr.ev_sock is None:
            self.needs_struct = True   # reconectámos: reavaliar tudo

        if self.needs_struct:
            self.scene.refresh_structure(force=True)
            self.needs_struct = False
        else:
            self.scene.refresh_structure()

        # só consulta o cursor quando ele decide alguma coisa
        # (sem sobreposição a dock fica visível independentemente do rato)
        if self.scene.overlap or self.override:
            self.scene.refresh_cursor()

        # histerese da zona de reveal
        if not self.scene.overlap:
            self.override = False
        elif self.override:
            if not self.scene.cursor_in_reveal(REVEAL_LEAVE):
                self.override = False
        else:
            if self.scene.cursor_in_reveal(REVEAL_ENTER):
                self.override = True

        wanted = self.scene.wanted_visible(self.override)

        # estado real (a dock pode ter morrido/renascido por fora)
        if not self.dock.dry_run:
            running = bool(self.dock.pids())
            if running != self.visible:
                self.visible = running

        if wanted and not self.visible:
            self._schedule("show")
        elif not wanted and self.visible:
            self._schedule("hide")
        else:
            self.pending = None

        self._flush()

    def _schedule(self, op):
        if self.pending != op:
            self.pending = op
            self.pending_since = time.time()

    def _flush(self):
        """Aplica o pending quando: delay da transição OK + MIN_INTERVAL OK."""
        if not self.pending:
            return
        now = time.time()
        delay = SHOW_DELAY if self.pending == "show" else HIDE_DELAY
        if now - self.pending_since < delay:
            return
        if now - self.last_op < MIN_INTERVAL:
            return
        op = self.pending
        if op == "show":
            if self.dock.start():
                self.pending = None
                self.last_op = time.time()
                self.visible = True
        else:
            if self.dock.stop():
                self.pending = None
                self.last_op = time.time()
                self.visible = False


# ------------------------------------------------------------------
# Singleton (uma instância da dock, uma só autoridade)
# ------------------------------------------------------------------
def acquire_singleton():
    try:
        fd = os.open(LOCK_PATH, os.O_RDWR | os.O_CREAT, 0o644)
    except OSError:
        return None
    try:
        fcntl.flock(fd, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        os.close(fd)
        return None
    os.ftruncate(fd, 0)
    os.write(fd, str(os.getpid()).encode())
    return fd


def read_dock_height():
    try:
        import json
        with open(DOCK_CONFIG) as fh:
            text = fh.read()
        # JSONC: comentários // e /* */
        import re
        text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
        text = re.sub(r"^\s*//.*$", "", text, flags=re.M)
        cfg = json.loads(text)
        return float(cfg.get("height", 64))
    except Exception:
        return 64.0


def main():
    parser = argparse.ArgumentParser(
        description="Waybar dock auto-hide (geometria + reveal, start/stop)")
    parser.add_argument("--side", choices=["top", "bottom", "left", "right"],
                        default="bottom",
                        help="lado da dock (só 'bottom' é suportado)")
    parser.add_argument("--height", type=float, default=0.0,
                        help="altura da dock em px lógicos (0 = lê dock-config)")
    parser.add_argument("--foreground", action="store_true",
                        help="não ignorar SIGTERM (útil para debug)")
    parser.add_argument("--dry-run", action="store_true",
                        help="só registar as decisões, não tocar na dock")
    args = parser.parse_args()

    if args.side != "bottom":
        print("só --side bottom é suportado", file=sys.stderr)
        return 2

    lock = acquire_singleton()
    if lock is None:
        # já corre outra instância — sair em silêncio (singleton)
        return 0

    if args.height and args.height > 0:
        args.height = args.height
    else:
        args.height = read_dock_height()

    def _terminate(_sig, _frame):
        log("controller stop")
        try:
            os.close(lock)
        except OSError:
            pass
        sys.exit(0)

    signal.signal(signal.SIGTERM, _terminate)
    signal.signal(signal.SIGINT, _terminate)

    if not args.foreground:
        pass  # já é lançado com nohup/setsid pelo Refresh.sh

    try:
        Controller(args).run()
    except KeyboardInterrupt:
        pass
    finally:
        try:
            os.close(lock)
        except OSError:
            pass
    return 0


if __name__ == "__main__":
    sys.exit(main())
