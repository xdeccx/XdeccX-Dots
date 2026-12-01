#!/usr/bin/env python3
"""Collect real-time system, service, project, and log metrics for WS10 Dashboard."""

import glob
import json
import os
import socket
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

from common import expand_path, load_config, load_json, run_cmd

CPU_STATE_PATH = Path("/tmp/ws10-cpu-state.json")


def read_cpu_percent() -> float:
    """Compute CPU utilization % using delta against previous /proc/stat sample."""
    try:
        with open("/proc/stat", "r", encoding="utf-8") as fh:
            parts = fh.readline().split()
        vals = [int(x) for x in parts[1:]]
        idle = vals[3] + (vals[4] if len(vals) > 4 else 0)
        total = sum(vals)
    except (OSError, ValueError, IndexError):
        return 0.0

    prev = load_json(CPU_STATE_PATH, None)
    try:
        with open(CPU_STATE_PATH, "w", encoding="utf-8") as fh:
            json.dump({"idle": idle, "total": total}, fh)
    except OSError:
        pass

    if not prev or "total" not in prev:
        return 0.0
    dt = total - prev["total"]
    di = idle - prev["idle"]
    if dt <= 0:
        return 0.0
    pct = max(0.0, min(100.0, (1.0 - (di / dt)) * 100.0))
    return round(pct, 1)


def read_ram() -> dict:
    """Read MemTotal and MemAvailable from /proc/meminfo."""
    info = {}
    try:
        with open("/proc/meminfo", "r", encoding="utf-8") as fh:
            for line in fh:
                key, rest = line.split(":", 1)
                info[key] = int(rest.strip().split()[0])
    except (OSError, ValueError):
        return {"percent": 0, "used_gb": 0.0, "total_gb": 0.0}

    total_kb = info.get("MemTotal", 0)
    avail_kb = info.get("MemAvailable", 0)
    used_kb = max(0, total_kb - avail_kb)
    total_gb = total_kb / (1024 * 1024)
    used_gb = used_kb / (1024 * 1024)
    pct = round((used_kb / total_kb) * 100) if total_kb > 0 else 0
    return {
        "percent": pct,
        "used_gb": round(used_gb, 1),
        "total_gb": round(total_gb, 1),
    }


def read_gpu() -> dict:
    """Read AMD/sysfs GPU busy %, temperature, and VRAM usage."""
    busy = None
    temp = None
    vram_used_mb = None
    vram_total_mb = None

    for card in sorted(glob.glob("/sys/class/drm/card*/device")):
        busy_file = Path(card) / "gpu_busy_percent"
        if busy_file.exists():
            try:
                busy = int(busy_file.read_text(encoding="utf-8").strip())
            except (OSError, ValueError):
                pass
            vram_u = Path(card) / "mem_info_vram_used"
            vram_t = Path(card) / "mem_info_vram_total"
            try:
                if vram_u.exists() and vram_t.exists():
                    vram_used_mb = round(int(vram_u.read_text().strip()) / (1024 * 1024))
                    vram_total_mb = round(int(vram_t.read_text().strip()) / (1024 * 1024))
            except (OSError, ValueError):
                pass
            for hwmon in sorted(glob.glob(f"{card}/hwmon/hwmon*/temp1_input")):
                try:
                    temp = round(int(Path(hwmon).read_text(encoding="utf-8").strip()) / 1000)
                    break
                except (OSError, ValueError):
                    pass
            break

    return {
        "busy": busy if busy is not None else 0,
        "temp": temp if temp is not None else 0,
        "vram_used_mb": vram_used_mb,
        "vram_total_mb": vram_total_mb,
        "available": busy is not None,
    }


def read_disks() -> dict:
    """Read root and home disk usage percentages."""
    def pct_for(mount: str) -> int:
        try:
            st = os.statvfs(mount)
            total = st.f_blocks * st.f_frsize
            avail = st.f_bavail * st.f_frsize
            if total <= 0:
                return 0
            return round(((total - avail) / total) * 100)
        except OSError:
            return 0

    return {"root_pct": pct_for("/"), "home_pct": pct_for("/home")}


def http_get_json(url: str, timeout: float = 0.6):
    """Fetch JSON from an HTTP endpoint with a tight timeout."""
    try:
        req = urllib.request.Request(url, method="GET")
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return json.loads(resp.read().decode("utf-8"))
    except (OSError, urllib.error.URLError, ValueError):
        return None


def tcp_open(host: str, port: int, timeout: float = 0.4) -> bool:
    """Return True if host:port accepts a TCP connection."""
    if not host or not port:
        return False
    try:
        with socket.create_connection((host, int(port)), timeout=timeout):
            return True
    except OSError:
        return False


def check_systemd_user(unit: str) -> str:
    """Return systemd --user is-active state ('active', 'inactive', etc.)."""
    if not unit:
        return "unknown"
    _, out = run_cmd(["systemctl", "--user", "is-active", unit], timeout=0.8)
    return out or "inactive"


def read_ollama(cfg: dict) -> dict:
    """Query Ollama /api/ps and /api/tags at the configured URL."""
    ocfg = cfg.get("services", {}).get("ollama", {})
    base_url = (ocfg.get("url") or "").rstrip("/")
    default_model = ocfg.get("default_model") or "local model"
    if not base_url:
        return {"status": "UNCONFIGURED", "state": "offline", "model": default_model}

    ps_data = http_get_json(f"{base_url}/api/ps", timeout=0.5)
    if ps_data is None:
        return {"status": "OFFLINE", "state": "offline", "model": default_model}

    running_models = ps_data.get("models") or []
    if running_models:
        active_name = running_models[0].get("name") or running_models[0].get("model") or default_model
        return {"status": "RUNNING", "state": "online", "model": active_name}

    tags_data = http_get_json(f"{base_url}/api/tags", timeout=0.5)
    models = (tags_data or {}).get("models") or []
    model_name = models[0].get("name", default_model) if models else default_model
    return {"status": "IDLE", "state": "active", "model": model_name}


def read_tailscale(cfg: dict) -> dict:
    """Return Tailscale VPN state from `tailscale status --json`."""
    tcfg = cfg.get("services", {}).get("tailscale", {})
    if not tcfg.get("enabled", True):
        return {"state": "offline", "detail": "DISABLED"}

    rc, out = run_cmd(["tailscale", "status", "--json"], timeout=1.2)
    if rc != 0 or not out:
        return {"state": "offline", "detail": "OFFLINE"}

    try:
        data = json.loads(out)
    except ValueError:
        return {"state": "offline", "detail": "OFFLINE"}

    backend = data.get("BackendState", "")
    online_count = 1 if backend == "Running" else 0
    for peer in (data.get("Peer") or {}).values():
        if peer.get("Online"):
            online_count += 1

    if backend == "Running":
        return {"state": "active", "detail": f"CONNECTED • {online_count} nodes"}
    return {"state": "offline", "detail": backend or "OFFLINE"}


def read_node(cfg: dict) -> dict:
    """Check a configured remote node over SSH/TCP."""
    ncfg = cfg.get("services", {}).get("node", {})
    host = (ncfg.get("host") or "").strip()
    port = int(ncfg.get("ssh_port", 22))
    if not host:
        return {"state": "offline", "detail": "UNCONFIGURED"}
    if not tcp_open(host, port, timeout=0.35):
        return {"state": "offline", "detail": "OFFLINE"}

    user = (ncfg.get("ssh_user") or "").strip()
    target = f"{user}@{host}" if user else host
    temp_cmd = ncfg.get("temp_command") or ""
    if temp_cmd:
        rc, temp_out = run_cmd(
            ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=1", target, temp_cmd],
            timeout=1.2,
        )
        if rc == 0 and temp_out.isdigit():
            return {"state": "online", "detail": f"ONLINE • {round(int(temp_out) / 1000)}°C • SSH"}
    return {"state": "online", "detail": "ONLINE • SSH"}


def read_web(cfg: dict) -> dict:
    """Check a configured HTTP/TCP service and optional systemd --user unit."""
    wcfg = cfg.get("services", {}).get("web", {})
    host = (wcfg.get("host") or "127.0.0.1").strip()
    port = int(wcfg.get("port", 0) or 0)
    unit = wcfg.get("systemd_user") or ""
    unit_state = check_systemd_user(unit)
    up = tcp_open(host, port, timeout=0.25) or tcp_open("127.0.0.1", port, timeout=0.2)

    if up:
        return {"state": "online", "detail": f"ACTIVE (port {port})"}
    if unit_state == "active":
        return {"state": "active", "detail": "UNIT ACTIVE • port idle"}
    return {"state": "offline", "detail": "IDLE"}


def read_process(cfg: dict) -> dict:
    """Check a configured process pattern and optional TCP endpoint."""
    pcfg = cfg.get("services", {}).get("process", {})
    pattern = (pcfg.get("process_pattern") or "").strip()
    host = (pcfg.get("host") or "").strip()
    port = int(pcfg.get("port", 0) or 0)

    if not pattern and not host:
        return {"state": "offline", "detail": "UNCONFIGURED"}

    running = False
    if pattern:
        rc, _ = run_cmd(["pgrep", "-f", pattern], timeout=0.5)
        running = rc == 0
    if not running and host:
        running = tcp_open(host, port, timeout=0.25)

    if running:
        return {"state": "online", "detail": f"RUNNING ({host or 'local'})"}
    return {"state": "offline", "detail": "IDLE"}


def read_services(cfg: dict) -> dict:
    """Collect status for the configured Lab & Homelab services."""
    ollama = read_ollama(cfg)
    return {
        "tailscale": read_tailscale(cfg),
        "node": read_node(cfg),
        "web": read_web(cfg),
        "process": read_process(cfg),
        "ollama": {
            "state": ollama["state"],
            "detail": f"{ollama['status']} • {ollama['model']}",
            "model": ollama["model"],
            "status_word": ollama["status"],
        },
    }


def read_projects(cfg: dict) -> list[dict]:
    """Read Git branch/dirty status or configured fallback metadata."""
    out = []
    for proj in cfg.get("projects", []):
        path = Path(expand_path(proj.get("path", "")))
        key = proj.get("key", "")
        git_dir = path / ".git"
        if git_dir.exists():
            rc_b, branch = run_cmd(["git", "-C", str(path), "branch", "--show-current"], timeout=0.8)
            rc_s, dirty_raw = run_cmd(["git", "-C", str(path), "status", "--porcelain"], timeout=0.8)
            branch = branch or "HEAD"
            dirty_cnt = len([ln for ln in dirty_raw.splitlines() if ln.strip()]) if rc_s == 0 else 0
            status_tag = f"{dirty_cnt} uncommitted" if dirty_cnt > 0 else "clean"
            meta = f"git: {branch} [{status_tag}]" if rc_b == 0 else proj.get("fallback_meta", "local")
        elif proj.get("systemd_user"):
            meta = f"systemd: {check_systemd_user(proj['systemd_user'])}"
        else:
            meta = proj.get("fallback_meta", "local")

        out.append({
            "key": key,
            "name": proj.get("name", key),
            "meta": meta,
            "action_label": proj.get("action_label", "Open"),
            "exists": path.exists(),
        })
    return out


def read_logs(cfg: dict) -> list[str]:
    """Gather concise real log/status lines from configured sources."""
    lines = []
    lcfg = cfg.get("logs", {})

    for item in lcfg.get("files", []):
        path = Path(expand_path(item.get("path", "")))
        if not path.exists():
            continue
        try:
            with open(path, "rb") as fh:
                fh.seek(0, os.SEEK_END)
                size = fh.tell()
                fh.seek(max(0, size - 4096))
                chunk = fh.read().decode("utf-8", errors="replace")
            recent = [ln.strip() for ln in chunk.splitlines() if ln.strip()]
            if recent:
                lines.append(f"{item.get('label', path.name)}: {recent[-1][:72]}")
        except OSError:
            pass

    for item in lcfg.get("repos", []):
        path = expand_path(item.get("path", ""))
        if (Path(path) / ".git").exists():
            rc, msg = run_cmd(["git", "-C", path, "log", "-1", "--pretty=format:%h %s"], timeout=0.6)
            if rc == 0 and msg:
                lines.append(f"{item.get('label', Path(path).name)} git: {msg[:68]}")

    for item in lcfg.get("units", []):
        unit = item.get("unit", "")
        if not unit:
            continue
        args = ["journalctl", "--user" if item.get("user", True) else "--system", "-u", unit, "-n", "1", "--no-pager", "-o", "cat"]
        rc, msg = run_cmd(args, timeout=0.8)
        if rc == 0 and msg:
            lines.append(f"{item.get('label', unit)}: {msg[-72:]}")

    if len(lines) < 4:
        lines.append(f"snapshot: {datetime.now().strftime('%H:%M:%S')} • Hyprland active")

    return lines[:4]


def read_gamemode() -> bool:
    """Return True if Hyprland animations are disabled (Game Mode active)."""
    rc, out = run_cmd(["hyprctl", "getoption", "animations:enabled", "-j"], timeout=0.6)
    if rc == 0 and out:
        try:
            return int(json.loads(out).get("int", 1)) == 0
        except (ValueError, TypeError):
            pass
    return False


def read_noise_suppress() -> bool:
    """Return True if PipeWire module-echo-cancel is currently loaded."""
    rc, out = run_cmd(["pactl", "list", "short", "modules"], timeout=0.6)
    return rc == 0 and ("module-echo-cancel" in out or "ws10_noise_suppress" in out)


def main() -> None:
    cfg = load_config()
    payload = {
        "cpu": read_cpu_percent(),
        "ram": read_ram(),
        "gpu": read_gpu(),
        "disks": read_disks(),
        "services": read_services(cfg),
        "projects": read_projects(cfg),
        "logs": read_logs(cfg),
        "gamemode": read_gamemode(),
        "noise_suppress": read_noise_suppress(),
        "timestamp": datetime.now().strftime("%H:%M:%S"),
    }
    print(json.dumps(payload, ensure_ascii=False))


if __name__ == "__main__":
    main()
