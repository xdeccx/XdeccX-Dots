#!/usr/bin/env python3
"""Atomic state controller for data/pomodoro.json."""

import json
import sys
from datetime import date

from common import DATA_DIR, atomic_write_json, load_json

POMO_PATH = DATA_DIR / "pomodoro.json"


def main() -> None:
    args = sys.argv[1:]
    cmd = args[0] if args else "get"
    today = date.today().isoformat()

    state = load_json(POMO_PATH, {"date": today, "completed_today": 0, "daily_goal": 4})
    if state.get("date") != today:
        state["date"] = today
        state["completed_today"] = 0
        atomic_write_json(POMO_PATH, state)

    if cmd == "complete":
        state["completed_today"] = int(state.get("completed_today", 0)) + 1
        atomic_write_json(POMO_PATH, state)
    elif cmd == "reset_today":
        state["completed_today"] = 0
        atomic_write_json(POMO_PATH, state)

    print(json.dumps(state, ensure_ascii=False))


if __name__ == "__main__":
    main()
