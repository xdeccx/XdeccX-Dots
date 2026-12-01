#!/usr/bin/env python3
"""Action dispatcher for WS10 Dashboard buttons and toggles."""

import os
import re
import socket
import subprocess
import sys

from common import expand_path, load_config, notify, run_cmd


def spawn(cmd: list[str], cwd: str | None = None) -> None:
    """Spawn a detached process without blocking the UI."""
    subprocess.Popen(
        cmd,
        cwd=cwd if cwd and os.path.isdir(cwd) else None,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def send_wol(cfg: dict) -> None:
    """Send pure-Python UDP Wake-on-LAN magic packet using data/config.json."""
    wol_cfg = cfg.get("services", {}).get("wol", {})
    mac = (wol_cfg.get("mac") or "").strip()
    clean = re.sub(r"[^0-9a-fA-F]", "", mac)
    if len(clean) != 12 or clean in ("000000000000", "ffffffffffff"):
        notify(
            "Wake-on-LAN not configured",
            "Set services.wol.mac in data/config.json",
            urgency="normal",
        )
        return

    payload = b"\xff" * 6 + bytes.fromhex(clean) * 16
    broadcast = wol_cfg.get("broadcast", "255.255.255.255")
    port = int(wol_cfg.get("port", 9))

    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sock:
            sock.setsockopt(socket.SOL_SOCKET, socket.SO_BROADCAST, 1)
            sock.sendto(payload, (broadcast, port))
        notify("Wake-on-LAN sent", f"Magic packet -> {mac} ({broadcast}:{port})")
    except OSError as exc:
        notify("Wake-on-LAN error", str(exc), urgency="critical")


def handle_project(cfg: dict, key: str) -> None:
    """Launch the primary action for a given project key."""
    cmds = cfg.get("commands", {})
    term = cmds.get("terminal", "kitty")
    projects = {p.get("key"): p for p in cfg.get("projects", [])}
    proj = projects.get(key)
    if not proj:
        return

    atype = proj.get("action_type")
    path = expand_path(proj.get("path", "~"))

    if atype == "web":
        url = proj.get("url", "http://127.0.0.1:3000")
        spawn(["xdg-open", url])
    elif atype == "command":
        command = expand_path(proj.get("command", ""))
        if command:
            spawn([term, "bash", "-lc", f"{command}; read -rp 'Press Enter to close...'"], cwd=path)
        else:
            spawn([term], cwd=path)
    elif atype == "terminal":
        spawn([term], cwd=path)
    elif atype == "godot":
        pdir = expand_path(proj.get("project_dir", path))
        godot_bin = expand_path(cmds.get("godot", "godot"))
        spawn([godot_bin, "--editor", "--path", pdir], cwd=path)
    elif atype == "logs":
        log_path = expand_path(proj.get("log_path", ""))
        unit = proj.get("systemd_user", "")
        if log_path and os.path.exists(log_path):
            spawn([term, "bash", "-lc", f"tail -n 60 -f '{log_path}'"], cwd=path)
        elif unit:
            spawn([term, "bash", "-lc", f"journalctl --user -u {unit} -n 60 -f"], cwd=path)
        else:
            notify("Logs not configured", f"Set log_path or systemd_user for project '{key}'.")
    else:
        notify("Unknown project action", f"Project '{key}' has action_type='{atype}'.")


def toggle_noise_suppress() -> None:
    """Toggle PipeWire module-echo-cancel via pactl."""
    rc, out = run_cmd(["pactl", "list", "short", "modules"], timeout=1.0)
    loaded_ids = []
    if rc == 0:
        for line in out.splitlines():
            if "module-echo-cancel" in line or "ws10_noise_suppress" in line:
                mod_id = line.split()[0]
                if mod_id.isdigit():
                    loaded_ids.append(mod_id)

    if loaded_ids:
        for mid in loaded_ids:
            run_cmd(["pactl", "unload-module", mid], timeout=1.0)
        notify("Noise Suppress", "Disabled")
    else:
        rc2, _ = run_cmd(
            [
                "pactl",
                "load-module",
                "module-echo-cancel",
                "aec_method=webrtc",
                "source_name=ws10_noise_suppress",
            ],
            timeout=1.5,
        )
        if rc2 == 0:
            notify("Noise Suppress", "Enabled (PipeWire echo-cancel)")
        else:
            notify("Noise Suppress", "Failed to load module-echo-cancel", urgency="critical")


def restart_service(cfg: dict, key: str) -> None:
    """Restart the systemd --user unit configured for a service key."""
    services = cfg.get("services", {})
    service = services.get(key) or {}
    unit = service.get("systemd_user", "")
    if not unit:
        notify("Service not configured", f"Set services.{key}.systemd_user in data/config.json.")
        return
    rc, _ = run_cmd(["systemctl", "--user", "restart", unit], timeout=2.5)
    notify("Service restart", f"{unit}: {'restarted' if rc == 0 else 'failed'}", urgency="normal" if rc == 0 else "critical")


def main() -> None:
    if len(sys.argv) < 2:
        return
    action = sys.argv[1]
    arg = sys.argv[2] if len(sys.argv) > 2 else ""
    cfg = load_config()
    cmds = cfg.get("commands", {})
    term = cmds.get("terminal", "kitty")
    editor = cmds.get("editor", "zed")
    projects_root = expand_path(cmds.get("projects_root", "~/Projects"))

    if action == "wol":
        send_wol(cfg)
    elif action == "project":
        handle_project(cfg, arg)
    elif action == "open_editor":
        spawn([editor, projects_root])
    elif action == "launch_terminal":
        spawn([term], cwd=projects_root)
    elif action == "restart_service":
        restart_service(cfg, arg or "web")
    elif action == "ssh":
        ncfg = cfg.get("services", {}).get("node", {})
        host = (ncfg.get("host") or "").strip()
        user = (ncfg.get("ssh_user") or "").strip()
        if not host:
            notify("SSH not configured", "Set services.node.host in data/config.json")
            return
        target = f"{user}@{host}" if user else host
        spawn([term, "bash", "-lc", f"ssh {target}; read -rp 'Press Enter to close...'"])
    elif action == "restart_wifi":
        command = cmds.get("wifi_restart", "nmcli radio wifi off && sleep 1 && nmcli radio wifi on")
        spawn(["bash", "-lc", command])
    elif action == "toggle_gamemode":
        gm = expand_path(cmds.get("gamemode_script", "~/.config/hypr/scripts/GameMode.sh"))
        spawn(["bash", gm])
    elif action == "screenshot":
        ss = expand_path(cmds.get("screenshot_script", "~/.config/hypr/scripts/ScreenShot.sh --area"))
        spawn(["bash", "-lc", f"sleep 0.15 && {ss}"])
    elif action == "toggle_noise_suppress":
        toggle_noise_suppress()


if __name__ == "__main__":
    main()
