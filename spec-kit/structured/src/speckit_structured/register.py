"""Contribution requests and their decisions in the clerk's register of independent reviews."""

from __future__ import annotations

import json
from collections.abc import Iterable
from pathlib import Path
from typing import Any

ACCEPTED = "accepted"
ADVERSE = "adverse"
PENDING = "pending"
NO_REQUEST = "no request"
REVIEWS_REQUIRED = 2


def load(directory: Path) -> list[dict[str, Any]]:
    """Read every entry. A host that cannot read the register has none to index."""
    try:
        return [json.loads(path.read_text(encoding="utf-8"))
                for path in directory.iterdir() if path.suffix == ".json"]
    except OSError:
        return []


def _state(outcomes: list[str]) -> str:
    if any(outcome != "aligned" for outcome in outcomes):
        return ADVERSE
    return ACCEPTED if len(outcomes) >= REVIEWS_REQUIRED else PENDING


def decisions(entries: Iterable[dict[str, Any]]) -> list[dict[str, Any]]:
    """Every contribution request with the runs and commits it covers and the state of its reviews."""
    requests = []
    outcomes: dict[int, list[str]] = {}
    for entry in entries:
        if entry["form"] == "request" and entry["subject"]["phase"] == "contribution":
            requests.append(entry)
        elif entry["form"] == "review" and "outcome" in entry:
            outcomes.setdefault(entry["request"], []).append(entry["outcome"])
    return [
        {
            "request": entry["number"],
            "repository": entry["subject"]["repository"],
            "unit": entry["subject"]["unit"],
            "runs": entry["subject"]["runs"],
            "commits": {*((entry["facts"] or {}).get("commits") or ()), *(entry["subject"]["commits"] or ())},
            "revision": entry["subject"]["revision"],
            "state": _state(outcomes.get(entry["number"], [])),
        }
        for entry in requests
    ]
