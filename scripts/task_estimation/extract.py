"""Recheck Codex counters and receipt locations on the shared memory host."""

import json
import subprocess
from pathlib import Path


def verify(task):
    session = task["session"]
    ids = {part["id"] for part in task["parts"]}
    raw = subprocess.check_output(["memory", "export", str(session), "--to", "-"])
    turns = {}
    active = None
    for line in raw.splitlines():
        event = json.loads(line)
        data = event["payload"]
        kind = data.get("type")
        if kind == "task_started":
            active = data["turn_id"]
            if active in ids:
                if active in turns:
                    raise ValueError("duplicate turn")
                turns[active] = []
        if active in ids:
            turns[active].append(event)
        if kind in ("task_complete", "turn_aborted"):
            active = None

    for part in task["parts"]:
        events = turns[part["id"]]
        end = events[-1]["payload"]
        # A turn boundary supplies a duration only. Review the task receipt separately.
        actual = {"id": end["turn_id"], "ms": end["duration_ms"]}
        for event in events:
            data = event["payload"]
            if event["type"] == "token_usage_record" and data.get("turn_token_usage"):
                if data["turn_id"] != part["id"]:
                    raise ValueError("unexpected usage owner")
                # These snapshots accumulate within a turn. Take only the last.
                usage = data["turn_token_usage"]
                actual.update(output=usage["output_tokens"], cached=usage["cached_input_tokens"],
                              uncached=usage["input_tokens"] - usage["cached_input_tokens"])
        if actual != part:
            raise ValueError((session, part, actual))
    for index in task["checks"]:
        if events[index]["payload"]["type"] not in ("function_call_output", "custom_tool_call_output"):
            raise ValueError((session, index))
    print(session, len(turns), "turns verified")


if __name__ == "__main__":
    for unit in json.loads(Path(__file__).with_name("evidence.json").read_text()):
        if "n" in unit:
            verify(unit)
