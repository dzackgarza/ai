"""Reproduce task-level elapsed times from the frozen durable Work sample.

The four units and push events were checked against the corresponding
Spec Kit trailers, task checkbox changes and ancestry of main. The other
two ledgers were unchecked. Event offsets are zero-based in memory 10351.
"""

import json
import re
import subprocess
from datetime import datetime, timedelta

THREAD = "6b311734-97c8-83ea-8775-c37d7507808c"
STARTS = {
    "089:T032": {"9baf61e5": 3611},
    "050:T003": {"9526e43b": 4521},
    "025:T001": {"27928606": 6577, "5b9649cf": 9078},
    "024:T001": {"23c6c150": 8237},
    "089:T033": {"49d498bb": 8376},
    "089:T034": {"7e8ee055": 10327},
}
# (units.jsonl row, push log, commit prefix on main)
LANDED = {
    "089:T032": (6101, 8045, "8489d6ac"),
    "050:T003": (8001, 8001, "78d40a48"),
    "089:T033": (9933, 9933, "7c43326a"),
    "089:T034": (11556, 11556, "33a3d499"),
}
OPEN = {"025:T001": 11747, "024:T001": 11627}


def result_text(event):
    item = event["item"]
    structured = (item.get("result") or {}).get("structuredContent") or {}
    return item.get("aggregatedOutput") or structured.get("output") or ""


def landing(task, unit_log, push_log, prefix):
    for line in unit_log.splitlines():
        if prefix not in line or not line.startswith("{"):
            continue
        row = json.loads(line)
        if task in row.get("tasks", []) and row.get("sha", "").startswith(prefix):
            break
    else:
        raise ValueError("no matching Spec Kit task and commit")
    # First push for this execution, excluding later task IDs in the same run.
    for line in push_log.splitlines():
        if "git-push-execute" in line and (line.startswith('["git-push-execute",')
                                           or "git-push-execute completed" in line):
            timestamp = re.search(r"\d{4}-\d\d-\d\dT[\d:.]+(?:[+]00:00|Z)", line)
            if timestamp:
                return row["sha"], timestamp.group()
    raise ValueError("missing Spec Kit push")


def measure(name, runs, events):
    task = name.split(":")[1]
    for run, index in runs.items():
        event = events[index]
        if ('"run_id":"' + run + '"') not in result_text(event)[:90] or (
                "speckit-flow start " not in event["item"]["command"]):
            raise ValueError(f"start event changed for {run}")
    start = events[min(runs.values())]["timestamp"]
    if name in LANDED:
        unit, push, prefix = LANDED[name]
        sha, end = landing(task, result_text(events[unit]), result_text(events[push]), prefix)
        repo = "lean-cas-dsl-leaves" if name.startswith("089:") else "ai"
        endpoint = dict(unitEvent=unit, pushEvent=push, branch="main",
                        commit=f"https://github.com/dzackgarza/{repo}/commit/{sha}")
    else:
        index = OPEN[name]
        state = json.loads(result_text(events[index]).splitlines()[0])
        if state["status"] != "paused" or state["run_id"] != list(runs)[-1]:
            raise ValueError("expected a paused Spec Kit run")
        end = events[index]["timestamp"]
        endpoint = dict(openEvent=index)
    delta = datetime.fromisoformat(end) - datetime.fromisoformat(start)
    if delta.total_seconds() <= 0:
        raise ValueError("invalid interval")
    return dict(task=name, runs=runs, started=start, through=end,
                elapsedMs=delta // timedelta(milliseconds=1), lowerBound=name in OPEN,
                outputTokens=None, uncachedInputTokens=None, cacheReadTokens=None, **endpoint)


def rebuild():
    raw = subprocess.check_output(["memory", "export", "10351", "--to", "-"])
    events = [json.loads(line) for line in raw.splitlines()]
    if events[0]["payload"]["id"] != THREAD:
        raise ValueError("wrong Work session")
    return [measure(name, runs, events) for name, runs in STARTS.items()]


if __name__ == "__main__":
    print(json.dumps(rebuild(), indent=2))
