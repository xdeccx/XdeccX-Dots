#!/usr/bin/env python3
"""Atomic CRUD CLI for data/todos.json."""

import json
import sys
import uuid
from datetime import datetime, timezone

from common import DATA_DIR, atomic_write_json, load_json

TODOS_PATH = DATA_DIR / "todos.json"


def main() -> None:
    args = sys.argv[1:]
    cmd = args[0] if args else "list"
    todos = load_json(TODOS_PATH, [])
    if not isinstance(todos, list):
        todos = []

    if cmd == "add" and len(args) >= 2:
        text = " ".join(args[1:]).strip()
        if text:
            todos.append({
                "id": f"todo-{uuid.uuid4().hex[:8]}",
                "text": text,
                "done": False,
                "created_at": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            })
            atomic_write_json(TODOS_PATH, todos)
    elif cmd == "toggle" and len(args) >= 2:
        tid = args[1]
        for item in todos:
            if item.get("id") == tid:
                item["done"] = not bool(item.get("done", False))
                break
        atomic_write_json(TODOS_PATH, todos)
    elif cmd == "delete" and len(args) >= 2:
        tid = args[1]
        todos = [item for item in todos if item.get("id") != tid]
        atomic_write_json(TODOS_PATH, todos)

    print(json.dumps(todos, ensure_ascii=False))


if __name__ == "__main__":
    main()
