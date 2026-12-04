import json
import re
import sys
import tempfile
from pathlib import Path


def word_pairs(text: str) -> list[tuple[str, str]]:
    words = re.findall(r"\w+", text.casefold())
    return list(zip(words, words[1:]))


def normalized(text: str) -> str:
    words = re.findall(r"[a-z']+", text.casefold().replace("’", "'"))
    return f" {' '.join(words)} "


def repeats(earlier: str, reply: str) -> bool:
    known = set(word_pairs(earlier))
    pairs = word_pairs(reply)
    return bool(pairs) and sum(pair in known for pair in pairs) / len(pairs) >= 0.35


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
    message = stop.get("last_assistant_message") or ""
    matched_reply = Path(tempfile.gettempdir()) / f"stop-feedback-{stop['session_id']}.txt"
    if stop.get("stop_hook_active"):
        if "repeat_prompt" in rules and matched_reply.exists():
            earlier = matched_reply.read_text(encoding="utf-8")
            matched_reply.unlink()
            if repeats(earlier, message):
                continue_turn(rules["repeat_prompt"])
        return
    output = normalized(message)
    tagged = any(tag in message.casefold() for tag in ("[math]", "[answer]"))
    if tagged or not any(snippet in output for snippet in rules["snippets"]):
        return
    matched_reply.write_text(message, encoding="utf-8")
    continue_turn(rules["prompt"])
