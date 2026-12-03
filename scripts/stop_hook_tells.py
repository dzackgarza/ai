"""Select the clauses of each Stop hook from the labelled agent turns in datasets/.

A clause stays in a hook's list when it occurs in turns of at least SESSIONS
sessions of the hook's positive dataset and at least RATIO times as often there
as in the completed turns. The candidates are the clauses now in the list and
each run of two to four words that starts with a first-person word. A clause of
two function words is not a candidate.
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPO / "hooks"))
from stop_feedback import normalized

FIRST_PERSON = {"i", "i'm", "i've", "i'd", "i'll", "my", "me"}
FUNCTION_WORDS = FIRST_PERSON | {"a", "an", "the", "this", "that", "these", "those", "which", "who", "what", "it", "its", "and", "or", "but", "so", "then", "also", "because", "before", "after", "when", "while", "if", "as", "of", "in", "on", "at", "to", "for", "from", "with", "by", "is", "are", "was", "were", "be", "been", "being", "am", "has", "have", "had", "do", "does", "did", "not", "no", "only", "just", "now", "there", "here", "all", "some", "any", "each", "both", "more", "most", "very", "too", "than"}
HOOKS = {
    "unfinished-work": ("stopped-early-agent-turns", 4, 3),
    "process-narration": ("narrated-agent-turns", 5, 3),
}


def turns(dataset: str) -> list[tuple[str, str]]:
    lines = (REPO / "datasets" / dataset / "turns.jsonl").read_text(encoding="utf-8").splitlines()
    return [(turn["source"], normalized(turn["agent_turn"])) for turn in map(json.loads, lines)]


def first_person_clauses(text: str) -> set[str]:
    words = text.split()
    runs = (words[start:start + size] for size in (2, 3, 4) for start in range(len(words) - size + 1))
    return {f" {' '.join(run)} " for run in runs if run[0] in FIRST_PERSON}


def tells(listed: list[str], positive: list[tuple[str, str]], completed: list[tuple[str, str]], sessions: int, ratio: int) -> list[str]:
    candidates = {normalized(clause) for clause in listed if len(clause.split()) > 1}
    for _, text in positive:
        candidates |= first_person_clauses(text)
    candidates = {clause for clause in candidates if len(clause.split()) > 2 or set(clause.split()) - FUNCTION_WORDS}
    selected = set()
    for clause in candidates:
        found = len({source for source, text in positive if clause in text})
        accepted = sum(clause in text for _, text in completed)
        if found >= sessions and found >= ratio * max(accepted, 1):
            selected.add(clause)
    return sorted(clause for clause in selected if not any(other != clause and other in clause for other in selected))


def main() -> None:
    completed = turns("completed-agent-turns")
    for hook, (dataset, sessions, ratio) in HOOKS.items():
        rules_file = REPO / "hooks" / f"{hook}.json"
        rules = json.loads(rules_file.read_text(encoding="utf-8"))
        positive = turns(dataset)
        rules["snippets"] = tells(rules["snippets"], positive, completed, sessions, ratio)
        rules_file.write_text(json.dumps(rules, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
        fired = [sum(any(clause in text for clause in rules["snippets"]) for _, text in group) for group in (positive, completed)]
        print(f"{hook}: {len(rules['snippets'])} clauses; fires on {fired[0]} of {len(positive)} {dataset}, {fired[1]} of {len(completed)} completed-agent-turns")


if __name__ == "__main__":
    main()
