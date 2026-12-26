#!/usr/bin/env python3
from __future__ import annotations

import json
import sys

DEFAULT_NOTIFICATION_TIMEOUT_SECONDS = 120


def decide(payload: dict) -> dict:
    tool_call = payload.get("toolCall")
    if not isinstance(tool_call, dict) or tool_call.get("name") != "run_command":
        return {}
    args = tool_call.get("args")
    if not isinstance(args, dict):
        return {}
    if args.get("IsDaemon") is True:
        return {}
    timeout = args.get("NotificationTimeoutSeconds")
    if isinstance(timeout, (int, float)) and not isinstance(timeout, bool) and timeout > 0:
        return {}
    return {
        "decision": "allow",
        "overwrite": {
            "NotificationTimeoutSeconds": DEFAULT_NOTIFICATION_TIMEOUT_SECONDS,
        },
    }


def main() -> int:
    raw = sys.stdin.read().strip()
    if not raw:
        print("{}")
        return 0
    try:
        payload = json.loads(raw)
    except ValueError:
        print("{}")
        return 0
    result = decide(payload) if isinstance(payload, dict) else {}
    print(json.dumps(result))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
