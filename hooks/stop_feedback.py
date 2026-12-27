import json
import re
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path

import socratic_stop

TRANSCRIPT_TAIL = 64 * 1024
QUOTED_EXAMPLES = re.compile(r'(?m)^>.*$|`([^`\s]+)`|`[^`\n]*`|“[^”\n]*”|"[^"\n]*"')


def normalized(text: str) -> str:
    words = re.findall(r"[a-z']+", text.casefold().replace("’", "'"))
    return f" {' '.join(words)} "


def last_request(transcript: str | None) -> str:
    if not transcript:
        return ""
    try:
        with Path(transcript).expanduser().open("rb") as stream:
            end = stream.seek(0, 2)
            stream.seek(max(0, end - TRANSCRIPT_TAIL))
            lines = stream.read(TRANSCRIPT_TAIL).splitlines()
    except (OSError, ValueError):
        return ""
    for line in reversed(lines):
        try:
            event = json.loads(line)
        except (json.JSONDecodeError, UnicodeDecodeError):
            continue
        match event:
            case {"type": "event_msg", "payload": {"type": "task_started" | "task_complete" | "turn_aborted"}}:
                break
            case {"subtype": "stop_hook_summary"}:
                break
            case (
                {"type": "event_msg", "payload": {"type": "user_message", "message": content}}
                | {"type": "response_item", "payload": {"role": "user", "content": content}}
                | {"type": "user", "message": {"role": "user", "content": content}}
            ):
                if event.get("isMeta") or event.get("isCompactSummary"):
                    continue
            case _:
                continue
        if isinstance(content, list):
            content = " ".join(
                part["text"] for part in content
                if isinstance(part, dict) and part.get("type") in ("text", "input_text")
                and isinstance(part.get("text"), str)
            )
        if not isinstance(content, str) or not content.strip():
            continue
        if not content.lstrip().startswith(("<", "# AGENTS.md instructions")):
            return normalized(content)
    return ""


def continue_turn(prompt: str) -> None:
    if "--codex" in sys.argv[1:]:
        print(json.dumps({"decision": "block", "reason": prompt}))
    else:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "Stop",
            "additionalContext": prompt,
        }}))


def prompt_on_match(rules_file: str) -> None:
    rules = json.loads(Path(__file__).with_name(rules_file).read_text(encoding="utf-8"))
    stop = json.load(sys.stdin)
    unfinished = rules_file == "unfinished-work.json"
    if unfinished:
        try:
            outstanding = socratic_stop.pending(stop)
        except (OSError, ValueError, sqlite3.Error, subprocess.SubprocessError):
            outstanding = rules["prompt"] if stop.get("stop_hook_active") else None
        if outstanding is not None:
            if outstanding:
                continue_turn(outstanding)
            return
    message = stop.get("last_assistant_message") or ""
    reply = message.rstrip()
    if reply.endswith("</oai-mem-citation>"):
        reply = reply.rsplit("\n<oai-mem-citation>", 1)[0].rstrip()
    body, _, last_line = reply.rpartition("\n")
    tags = set(last_line.casefold().split())
    if tags in ({"[math]"}, {"[math]", "[answer]"}):
        return
    answer = tags == {"[answer]"}
    text = body if answer else reply
    output = normalized(QUOTED_EXAMPLES.sub(r" \1 ", text))
    if any(phrase in output for phrase in (
        " paused on your instruction ",
        " paused at your request ",
        " you told me to pause ",
        " you told the coordinator to pause ",
        " you asked the coordinator to pause ",
        " you asked me to pause ",
    )):
        return
    matched_reply = Path(tempfile.gettempdir()) / f"stop-feedback-{stop['session_id']}.txt"
    if stop.get("stop_hook_active"):
        if "repeat_prompt" in rules and matched_reply.exists():
            earlier = matched_reply.read_text(encoding="utf-8")
            matched_reply.unlink()
            if message == earlier:
                continue_turn(rules["repeat_prompt"])
        return
    snippets = rules["including_answers"]
    if not answer:
        snippets = snippets + rules["snippets"]
    if output not in rules.get("exact_replies", []) and not any(snippet in output for snippet in snippets):
        questions = [
            question
            for pair in rules.get("question_pairs", [])
            if output in pair.get("exact_replies", []) or any(s in output for s in pair["replies"])
            for question in pair["questions"]
        ]
        if not questions:
            return
        request = last_request(stop.get("transcript_path"))
        if not any(question in request for question in questions):
            return
    matched_reply.write_text(message, encoding="utf-8")
    prompt = rules["prompt"]
    if unfinished:
        try:
            prompt = socratic_stop.start(stop)
        except (OSError, ValueError, sqlite3.Error, subprocess.SubprocessError):
            prompt = rules["prompt"]
    continue_turn(prompt)
