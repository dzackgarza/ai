#!/usr/bin/env python3
import json
import os
import secrets
import sqlite3
import subprocess
import sys
from collections.abc import Iterator
from contextlib import closing
from pathlib import Path

HERE = Path(__file__).resolve()
FLOW = HERE.parents[1] / "spec-kit/workflows/formal/.lake/build/bin/flow"
STORE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "ai/stop"


def connect() -> sqlite3.Connection:
    STORE.mkdir(mode=0o700, parents=True, exist_ok=True)
    db = sqlite3.connect(STORE / "forms.sqlite")
    db.execute("CREATE TABLE IF NOT EXISTS exams (session TEXT PRIMARY KEY, token TEXT UNIQUE, "
               "transcript TEXT, offset INTEGER, history TEXT)")
    return db


def decide(history: list[dict]) -> dict:
    result = subprocess.run(
        [FLOW, "decide", "socratic"], input=json.dumps(history) + "\n",
        text=True, capture_output=True, timeout=5, check=True,
    )
    decision = json.loads(result.stdout)
    if "error" in decision:
        raise ValueError(decision["error"])
    return decision["ok"]


class Correction(Exception):
    pass


def field_name(decision: dict) -> str:
    form, = decision["forms"]
    field, = form[decision["question"]]
    return field


def render(token: str, decision: dict) -> str:
    prompt = decision["prompt"]
    if not decision["forms"]:
        return prompt
    field = field_name(decision)
    guide = {
        "tasks": "Use one line per task.\nTask: …",
        "actions": "Use one line per action.\nAction: …",
        "items": "List the numbers separated by commas.\nItems: …",
        "needs": "Repeat these two lines for each affected item.\nItem: …\nNeed: …",
    }[field]
    if decision["allowNone"]:
        guide += "\nIf none apply, write None."
    return (prompt + "\n\n" + guide + "\n\nSend the filled lines privately on stdin to\n"
            + f"~/.local/bin/submit-answer {token}")


def number(s: str) -> int:
    if not (s.isascii() and s.isdecimal()):
        raise Correction("Use the numbers beside the listed actions.")
    return int(s)


def parse_answer(decision: dict, text: str) -> dict:
    if not decision["forms"]:
        raise Correction("Follow the last instruction.")
    key = decision["question"]
    field = field_name(decision)
    if decision["allowNone"] and text.strip().casefold() == "none":
        return {key: {field: []}}
    rows = [line.partition(":") for line in text.splitlines() if line.strip()]
    labels = [k.strip().casefold() for k, _, _ in rows]
    values = [v.strip() for _, _, v in rows]
    if not rows or any(not sep for _, sep, _ in rows):
        raise Correction("Use the labels shown, with one answer per line.")
    if any(v in ("", "…", "...") for v in values):
        raise Correction("Supply a concrete answer for each line.")
    if field in ("tasks", "actions") and labels == [field[:-1]] * len(rows):
        return {key: {field: values}}
    if field == "items" and labels == ["items"]:
        return {key: {field: [number(n.strip()) for n in values[0].split(",")]}}
    if field == "needs" and labels == ["item", "need"] * (len(rows) // 2):
        return {key: {field: [{"item": number(i), "input": need}
                              for i, need in zip(values[::2], values[1::2], strict=True)]}}
    raise Correction("Use the labels shown, with one answer per line.")


def start(stop: dict) -> str:
    token = secrets.token_hex(16)
    decision = decide([])
    path = stop.get("transcript_path")
    offset = Path(path).stat().st_size if path and Path(path).is_file() else 0
    with closing(connect()) as db, db:
        db.execute("INSERT OR REPLACE INTO exams VALUES (?, ?, ?, ?, '[]')",
                   (stop["session_id"], token, path, offset))
    return render(token, decision)


def pending(stop: dict) -> str | None:
    if not (STORE / "forms.sqlite").is_file():
        return None
    with closing(connect()) as db, db:
        db.execute("BEGIN IMMEDIATE")
        row = db.execute("SELECT token, transcript, offset, history FROM exams WHERE session=?",
                         (stop["session_id"],)).fetchone()
        if not row:
            return None
        token, path, offset, raw = row
        history = json.loads(raw)
        if not stop.get("stop_hook_active") and (
            not path or path != stop.get("transcript_path") or not Path(path).is_file()
            or any(human_message(e) for e in events(path, offset))
        ):
            db.execute("DELETE FROM exams WHERE token=?", (token,))
            return None
        if history and "scope" in history[0]:
            history = []
            token = secrets.token_hex(16)
            db.execute("UPDATE exams SET history='[]', token=? WHERE session=?", (token, stop["session_id"]))
        decision = decide(history)
        if decision["question"] == "reply":
            db.execute("DELETE FROM exams WHERE token=?", (token,))
            return ""
        if decision["question"] == "owner":
            return ""
        if decision["question"] == "execute" and path and intervening_work(path, offset):
            return advance(db, token, path, offset, history, {"attempt": {}})
        return render(token, decision)


def events(path: str, offset: int) -> Iterator[dict]:
    with Path(path).open("rb") as stream:
        stream.seek(offset)
        for line in stream:
            try:
                event = json.loads(line)
            except ValueError:
                continue
            if not isinstance(event, dict) or event.get("isMeta") or event.get("isCompactSummary"):
                continue
            if event.get("type") == "response_item" and isinstance(event.get("payload"), dict):
                yield event["payload"]
            elif event.get("type") in ("user", "assistant"):
                message = event.get("message", {})
                if not isinstance(message, dict):
                    continue
                yield {"type": "message", "role": message.get("role"), "content": message.get("content")}
                if isinstance(message.get("content"), list):
                    yield from (p for p in message["content"] if isinstance(p, dict))


def human_message(event: dict) -> bool:
    if event.get("role") != "user" or event.get("type") != "message":
        return False
    content = event.get("content")
    if isinstance(content, list):
        content = "\n".join(p["text"] for p in content if isinstance(p, dict)
                            and p.get("type") in ("text", "input_text") and isinstance(p.get("text"), str))
    return (isinstance(content, str) and bool(content.strip())
            and not content.lstrip().startswith(("<", "# AGENTS.md instructions")))


def intervening_work(path: str, offset: int) -> bool:
    """A separate attempt opens another inquiry. Its output never answers one."""
    calls = set()
    for event in events(path, offset):
        match event.get("type"):
            case "function_call" | "custom_tool_call" | "tool_use":
                body = json.dumps(event)
                if HERE.name not in body and "submit-answer" not in body:
                    call = event.get("call_id") or event.get("id")
                    if call:
                        calls.add(call)
            case "function_call_output" | "custom_tool_call_output" | "tool_result":
                if (event.get("call_id") or event.get("tool_use_id")) in calls:
                    return True
    return False


def advance(db: sqlite3.Connection, token: str, path: str | None, offset: int,
            history: list[dict], entry: dict) -> str:
    history = [*history, entry]
    decision = decide(history)
    if decision["question"] == "execute" and path:
        offset = Path(path).stat().st_size
    next_token = secrets.token_hex(16)
    prompt = render(next_token, decision)
    db.execute("UPDATE exams SET history=?, offset=?, token=? WHERE token=?",
               (json.dumps(history), offset, next_token, token))
    return prompt


def submit(token: str, text: str) -> str:
    with closing(connect()) as db, db:
        db.execute("BEGIN IMMEDIATE")
        row = db.execute("SELECT transcript, offset, history FROM exams WHERE token=?", (token,)).fetchone()
        if not row:
            raise Correction("Use the command from the most recent question.")
        path, offset, raw = row
        history = json.loads(raw)
        before = decide(history)
        try:
            answer = parse_answer(before, text)
            return advance(db, token, path, offset, history, answer)
        except Correction as error:
            raise Correction(f"{error}\n\n{render(token, before)}") from None
        except ValueError:
            raise Correction("Use each listed number at most once.\n\n" + render(token, before)) from None


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit("Use the command from the most recent question.")
    try:
        print(submit(sys.argv[1], sys.stdin.read()))
    except Correction as error:
        raise SystemExit(str(error)) from None
    except (ValueError, OSError, sqlite3.Error, subprocess.SubprocessError):
        raise SystemExit("Could not record the answer. Retry the latest question.") from None
