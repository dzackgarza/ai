"""Contribution decisions in the clerk's register of independent reviews."""

from __future__ import annotations

import json
from collections.abc import Iterable
from pathlib import Path
from typing import Any

ACCEPTED = "accepted"
ADVERSE = "adverse"
PENDING = "review pending"
NO_REQUEST = "no request"
REVIEWS_REQUIRED = 2


def load(directory: Path) -> list[dict[str, Any]]:
    """Read every entry. An unreadable register decides nothing."""
    try:
        return [json.loads(path.read_text(encoding="utf-8"))
                for path in directory.iterdir() if path.suffix == ".json"]
    except OSError:
        return []


def decisions(entries: Iterable[dict[str, Any]]) -> dict[tuple[str, str], tuple[str, int]]:
    """Map (lowercase repository, unit) to the state and number of its latest contribution request."""
    latest: dict[tuple[str, str], int] = {}
    outcomes: dict[int, list[str]] = {}
    for entry in entries:
        if entry["form"] == "request" and entry["subject"]["phase"] == "contribution":
            subject = entry["subject"]
            key = (subject["repository"].lower(), subject["unit"])
            latest[key] = max(entry["number"], latest.get(key, 0))
        elif entry["form"] == "review" and "outcome" in entry:
            outcomes.setdefault(entry["request"], []).append(entry["outcome"])

    def state(request: int) -> str:
        finished = outcomes.get(request, [])
        if any(outcome != "aligned" for outcome in finished):
            return ADVERSE
        return ACCEPTED if len(finished) >= REVIEWS_REQUIRED else PENDING

    return {key: (state(request), request) for key, request in latest.items()}
