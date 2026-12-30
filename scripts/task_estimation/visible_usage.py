# /// script
# requires-python = ">=3.11"
# dependencies = ["tiktoken==0.14.0"]
# ///
"""Count visible Work text once per item. Provider usage stays separate."""

import hashlib
import json
import re
import shlex
import subprocess
from collections import Counter
from datetime import datetime
from pathlib import Path

import tiktoken

THREAD = "6b311734-97c8-83ea-8775-c37d7507808c"
GENERATED = ("assistant", "commands", "toolArguments", "changes")
RECEIVED = ("user", "delegations", "toolResults")
FIELDS = GENERATED + RECEIVED
ENCODING = "o200k_base"


def compact(obj):
    return json.dumps(obj, ensure_ascii=False, separators=(",", ":"), sort_keys=True)


def shell_text(command):
    # Undo the shell rendering of the submitted command when recoverable.
    try:
        parts = shlex.split(command)
    except ValueError:
        return command
    if len(parts) == 3 and parts[1] in ("-lc", "-c"):
        return parts[2]
    return command


def content(item):
    kind = item["type"]
    if kind == "agentMessage":
        return {"assistant": item["text"]}
    if kind == "commandExecution":
        return {"commands": shell_text(item["command"]), "toolResults": item.get("aggregatedOutput") or ""}
    if kind == "fileChange":
        return {"changes": "\n".join(c["path"] + "\n" + c["diff"] for c in item["changes"])}
    if kind == "mcpToolCall":
        result = item.get("result") or {}
        body = "\n".join(v["text"] for v in result.get("content", []) if v.get("type") == "text")
        if not body and item.get("error"):
            body = compact(item["error"])
        return {"toolArguments": compact({"name": item["tool"], "arguments": item["arguments"]}),
                "toolResults": body}
    if kind == "functionCallOutput":
        return {"delegations" if item.get("name") == "send_message" else "toolResults": item["output"]}
    if kind == "userMessage":
        return {"user": "\n".join(v.get("text", "") for v in item["content"])}
    if kind in ("reasoning", "contextCompaction"):
        return {}
    raise ValueError(f"unsupported item type: {kind}")


def totals(c):
    return {**{k: c[k] for k in FIELDS}, "visibleOutput": sum(c[k] for k in GENERATED),
            "visibleReceived": sum(c[k] for k in RECEIVED), "total": sum(c[k] for k in FIELDS)}


def measure(raw, tasks, *, strip_runs=False):
    events = list(map(json.loads, raw.splitlines()))
    if events[0]["payload"]["id"] != THREAD:
        raise ValueError("wrong Work thread")
    codec = tiktoken.get_encoding(ENCODING)
    summary = Counter()
    kinds = Counter()
    seen = set()
    windows = {t["task"]: (datetime.fromisoformat(t["started"]), datetime.fromisoformat(t["through"]))
               for t in tasks}
    tagged = {k: Counter() for k in windows}
    window = {k: Counter() for k in windows}
    assigned = Counter()
    owners = {run: t["task"] for t in tasks for run in t["runs"]}
    # Other runs on the same thread can share a command. Do not give it to one task.
    runs = set(owners) | {"b650bb35", "3f6d0934", "c36791a6"}
    tag = re.compile(r"(?<![a-f0-9])(?:" + "|".join(sorted(runs)) + r")(?![a-f0-9])")
    latest = None
    for event in events:
        if "item" not in event:
            continue
        item = event["item"]
        key = event["turnId"], item["id"]
        if key in seen:
            raise ValueError(f"duplicate event {key}")
        seen.add(key)
        when = datetime.fromisoformat(event["timestamp"])
        latest = max(latest, when) if latest else when
        kinds[item["type"]] += 1
        fields = content(item)
        if strip_runs:
            fields = {name: re.sub(r"[A-Za-z0-9_+/=-]{256,}", "", value)
                      for name, value in fields.items()}
        cost = Counter({name: len(codec.encode_ordinary(value)) for name, value in fields.items()})
        summary.update(cost)
        active = {name for name, (first, last) in windows.items() if first <= when <= last}
        for name in active:
            window[name].update(cost)
        # Inspect authored fields only, never mentions in tool results.
        text = "\n".join(fields.get(k, "") for k in GENERATED)
        matches = {owners.get(key) for key in tag.findall(text)}
        if len(matches) == 1:
            name = matches.pop()
            if name in active:
                assigned[name] += 1
                tagged[name].update(cost)
    return dict(thread=THREAD, snapshotSha256=hashlib.sha256(raw).hexdigest(),
                encoding=ENCODING, latest=latest.isoformat(), items=len(seen), kinds=dict(kinds),
                transcript=totals(summary),
                byTask={name: dict(taggedItems=assigned[name], runTagged=totals(tagged[name]),
                                   allConcurrentWork=totals(window[name])) for name in windows})


if __name__ == "__main__":
    tasks = json.loads(Path(__file__).with_name("workflow_evidence.json").read_text())
    raw = subprocess.check_output(["memory", "export", "10351", "--to", "-"])
    result = {"withTransfers": measure(raw, tasks),
              "withoutLongStrings": measure(raw, tasks, strip_runs=True)}
    print(json.dumps(result, indent=2))
