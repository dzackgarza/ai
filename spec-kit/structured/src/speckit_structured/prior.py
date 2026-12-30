"""The recorded search for existing formalizations, and the open Lean tasks that lack one.

Large formalizations appear weekly, so a proof that a plan calls for may already exist.
A plan therefore states, per task, which releases were searched and what was found.
Parsing accepts a plan without the record, because Git history is read through the same
parser. `unsearched` is the rule for work that has not been done yet.
"""

from __future__ import annotations

import datetime
from collections.abc import Collection
from typing import TYPE_CHECKING, Any

if TYPE_CHECKING:
    from .plan import PlanDocument, PlanUnit

SOURCE_KEYS = {"id", "repository", "revision", "license", "toolchain", "use", "compiles"}
RECORD_KEYS = {"tasks", "searched_on", "sources", "queries", "result", "matches", "note"}
RESULTS = {"found", "partial", "none", "recorded", "internal"}
# Results that no search in other repositories supports, with what their note has to say.
UNSEARCHED = {"internal": "why no published result can answer the task",
              "recorded": "where the repository names the existing result"}


def problems(search: Any, task_ids: Collection[str]) -> list[str]:
    """Each way in which the record contradicts itself or the plan."""
    if not isinstance(search, dict) or set(search) != {"sources", "records"} \
            or not all(isinstance(search[k], list) for k in search):
        return ["formalization_search holds exactly the lists sources and records"]
    bad: list[str] = []
    known: set[str] = set()
    for source in search["sources"]:
        if not isinstance(source, dict) or set(source) != SOURCE_KEYS \
                or not all(isinstance(v, str) and v for v in source.values()):
            bad.append(f"A source holds exactly the texts {', '.join(sorted(SOURCE_KEYS))}: {source!r}")
            continue
        if source["use"] not in {"mathlib", "require", "port"} or source["compiles"] not in {"yes", "no", "unknown"}:
            bad.append(f"Source {source['id']}: use is mathlib, require or port; compiles is yes, no or unknown")
        if source["id"] in known:
            bad.append(f"Duplicate source {source['id']}")
        known.add(source["id"])
    covered: set[str] = set()
    for record in search["records"]:
        if not isinstance(record, dict) or not RECORD_KEYS - {"note"} <= set(record) <= RECORD_KEYS \
                or not all(isinstance(record[k], list) for k in ("tasks", "sources", "queries", "matches")) \
                or not all(isinstance(v, str) and v for k in ("tasks", "sources", "queries") for v in record[k]) \
                or not isinstance(record.get("note", ""), str):
            bad.append(f"Malformed search record: {str(record)[:200]}")
            continue
        name = "Search record of " + (record["tasks"] or ["no task"])[0]
        result, matches = record["result"], record["matches"]
        if not record["tasks"]:
            bad.append(f"{name}: a record names its tasks")
        for tid in record["tasks"]:
            if tid not in task_ids:
                bad.append(f"{name}: unknown task {tid}")
            if tid in covered:
                bad.append(f"{tid} has two search records")
            covered.add(tid)
        try:
            datetime.date.fromisoformat(record["searched_on"])
        except (TypeError, ValueError):
            bad.append(f"{name}: searched_on is an ISO date")
        if result not in RESULTS:
            bad.append(f"{name}: result is one of {', '.join(sorted(RESULTS))}")
            continue
        if result in UNSEARCHED:
            if record["sources"] or record["queries"] or matches:
                bad.append(f"{name}: the result {result} has no sources, queries or matches")
        elif not record["sources"] or not record["queries"]:
            bad.append(f"{name}: state the sources that were searched and the queries")
        needed = {"partial": "what remains to be proved", **UNSEARCHED}.get(result)
        if needed and not record.get("note"):
            bad.append(f"{name}: a note says {needed}")
        if bool(matches) != (result in {"found", "partial"}):
            bad.append(f"{name}: matches are listed exactly for found and partial")
        for sid in record["sources"]:
            if sid not in known:
                bad.append(f"{name}: unknown source {sid}")
        for match in matches:
            if not isinstance(match, dict) or not {"source", "path", "declaration"} <= set(match) \
                    <= {"source", "path", "declaration", "differences"} \
                    or not all(isinstance(v, str) and v for v in match.values()):
                bad.append(f"{name}: a match holds source, path, declaration and optional differences")
            elif match["source"] not in record["sources"]:
                bad.append(f"{name}: match in {match['source']}, which the record does not list as searched")
    return bad


def records(plan: PlanDocument, task_ids: Collection[str]) -> list[dict[str, Any]]:
    """What the plan found for these tasks, with each match's repository and revision."""
    search = plan.formalization_search or {"sources": [], "records": []}
    sources = {s["id"]: s for s in search["sources"]}
    return [
        {"tasks": [t for t in r["tasks"] if t in task_ids], "searched_on": r["searched_on"], "result": r["result"],
         "matches": [{**m, "source": sources[m["source"]]} for m in r["matches"]],
         **({"note": r["note"]} if r.get("note") else {})}
        for r in search["records"] if set(task_ids) & set(r["tasks"])
    ]


def unsearched(plan: PlanDocument, unit: PlanUnit, completed: Collection[str] = ()) -> list[str]:
    """The unit's open tasks without a recorded search, when the unit writes Lean."""
    if not any(path.endswith(".lean") for path in unit.paths):
        return []
    covered = {t for r in (plan.formalization_search or {"records": []})["records"] for t in r["tasks"]}
    return [t for t in unit.task_ids if t not in completed and t not in covered]


def refusal(feature: str, tasks: list[str]) -> str:
    return (f"{feature}: no recorded search for existing formalizations for {', '.join(tasks)}. "
            "Search first and add the result to formalization_search in plan.json "
            "(spec-kit/workflows/README.md, Search before proving)")
