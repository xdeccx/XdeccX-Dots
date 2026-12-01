"""Shared path, JSON atomic I/O, and subprocess helpers for WS10 dashboard scripts."""

import json
import os
import subprocess
import tempfile
from pathlib import Path

BASE_DIR = Path(__file__).resolve().parent.parent
DATA_DIR = BASE_DIR / "data"
CONFIG_PATH = DATA_DIR / "config.json"


def load_json(path: Path, default):
    """Load JSON file safely, returning default on missing or corrupt file."""
    try:
        with open(path, "r", encoding="utf-8") as fh:
            return json.load(fh)
    except (OSError, json.JSONDecodeError):
        return default


def atomic_write_json(path: Path, payload) -> None:
    """Write JSON atomically using a temporary file in the same directory."""
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp_name = tempfile.mkstemp(prefix=path.name + ".", dir=str(path.parent))
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as fh:
            json.dump(payload, fh, indent=2, ensure_ascii=False)
            fh.write("\n")
        os.replace(tmp_name, path)
    except Exception:
        try:
            os.unlink(tmp_name)
        except OSError:
            pass
        raise


def load_config() -> dict:
    """Return dashboard configuration from data/config.json."""
    return load_json(CONFIG_PATH, {})


def expand_path(value: str) -> str:
    """Expand ~ and environment variables in a configured path."""
    return os.path.expanduser(os.path.expandvars(value or ""))


def run_cmd(args: list[str], timeout: float = 1.5) -> tuple[int, str]:
    """Run command without shell and return (returncode, stdout.strip())."""
    try:
        proc = subprocess.run(
            args,
            capture_output=True,
            text=True,
            timeout=timeout,
            check=False,
        )
        return proc.returncode, proc.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return 1, ""


def notify(summary: str, body: str = "", urgency: str = "normal") -> None:
    """Send desktop notification via notify-send without blocking."""
    cmd = ["notify-send", "-u", urgency, "-a", "WS10 Dashboard", summary]
    if body:
        cmd.append(body)
    try:
        subprocess.Popen(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except OSError:
        pass
