"""One-shot converter from legacy itree-task-document:v1 tasks.md into speckit.plan.v1 JSON."""

from __future__ import annotations

import json
import re
from decimal import Decimal
from typing import Any

from .plan import PlanSchemaError, parse_plan_dict

START_MARKER = "<!-- itree-task-document:v1:start -->"
END_MARKER = "<!-- itree-task-document:v1:end -->"
GITHUB_ISSUE_RE = re.compile(r"https://github\.com/([^/\s#]+/[^/\s#]+)/issues/([1-9][0-9]*)\b")
MILESTONE_RE = re.compile(r"^##\s+Milestone\s+([^:\s]+)\s*:\s*(.+)$")
UNIT_RE = re.compile(r"^###\s+Unit\s+([0-9]+[a-zA-Z0-9_-]*)\s*:\s*(.+)$")
BUDGET_RE = re.compile(r"^Budget:\s*([0-9]+(?:\.[0-9]+)?)h\b")
TASK_HEAD_RE = re.compile(r"^- \[(?P<box>[ xX])\] (?P<tid>T[0-9]+[a-z]?) id = (?P<raw>.+)$")
CONT_RE = re.compile(r"^    (?P<key>[a-z]+) = (?P<raw>.+)$")
QUALIFIED_RE = re.compile(r"^(?P<issue>[^/\s#]+/[^/\s#]+#[1-9][0-9]*):(?P<task>T[0-9]+[a-z]?)$")


PLAIN_TASK_RE = re.compile(r"^- \[(?P<box>[ xX])\] (?:\*\*)?(?P<tid>T[0-9]+[a-z]?)(?:\*\*)?\s+(?P<desc>.+)$")
UNNUMBERED_TASK_RE = re.compile(r"^- \[(?P<box>[ xX])\] (?P<desc>.+)$")


def _hours(value: Decimal) -> int | float:
    return int(value) if value == value.to_integral_value() else float(value)


def _total_hours(units: list[dict[str, Any]]) -> int | float:
    if not units:
        return 1
    return _hours(sum((Decimal(str(unit["budget_hours"])) for unit in units), Decimal(0)))


def _convert_plain_markdown_tasks(
    source: str,
    feature: str,
    workflow: str = "owner-sdd",
) -> tuple[dict[str, Any], dict[str, dict[str, Any]]]:
    """Convert legacy plain-Markdown Spec Kit tasks.md (without itree:v1 markers) to plan.json."""
    first_heading = next(
        (line.lstrip("# ").strip() for line in source.splitlines() if line.startswith("#")),
        feature,
    )
    title = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", first_heading)
    issue_match = GITHUB_ISSUE_RE.search(source)
    issue = f"{issue_match.group(1)}#{issue_match.group(2)}" if issue_match else None

    units: list[dict[str, Any]] = []
    tasks: list[dict[str, Any]] = []
    initial_states: dict[str, dict[str, Any]] = {}
    seen_ids: set[str] = set()
    reserved = {
        match["tid"] for line in source.splitlines()
        if (match := PLAIN_TASK_RE.match(line.strip()))
    }
    current_unit: dict[str, Any] | None = None

    for line in source.splitlines():
        u_match = UNIT_RE.match(line)
        if u_match:
            raw_num = u_match.group(1)
            base_id = f"U{int(raw_num):02d}" if raw_num.isdigit() else f"U{raw_num}"
            existing_ids = {u["id"] for u in units}
            unit_id = base_id
            suffix = 2
            while unit_id in existing_ids:
                unit_id = f"{base_id}_{suffix}"
                suffix += 1
            current_unit = {
                "id": unit_id,
                "milestone_id": "v1.0",
                "paths": [],
                "budget_hours": 1,
                "agent_class": "standard",
                "task_ids": [],
            }
            units.append(current_unit)
            continue

        if current_unit is not None and line.startswith("Paths:"):
            raw_paths = line.partition(":")[2].strip()
            current_unit["paths"] = [p.strip() for p in raw_paths.split(",") if p.strip()]
            continue

        b_match = BUDGET_RE.match(line)
        if current_unit is not None and b_match:
            current_unit["budget_hours"] = _hours(Decimal(b_match.group(1)))
            continue

        t_match = PLAIN_TASK_RE.match(line.strip())
        u_task_match = None if t_match else UNNUMBERED_TASK_RE.match(line.strip())
        if t_match or u_task_match:
            if t_match:
                tid = t_match.group("tid")
                completed = t_match.group("box").lower() == "x"
                desc = t_match.group("desc").strip()
            else:
                assert u_task_match is not None
                next_idx = len(tasks) + 1
                tid = f"T{next_idx:03d}"
                while tid in seen_ids or tid in reserved:
                    next_idx += 1
                    tid = f"T{next_idx:03d}"
                completed = u_task_match.group("box").lower() == "x"
                desc = u_task_match.group("desc").strip()
            if tid in seen_ids:
                continue
            seen_ids.add(tid)
            if current_unit is None:
                unit_id = f"U{len(units) + 1:02d}"
                unit = {
                    "id": unit_id,
                    "milestone_id": "v1.0",
                    "paths": [],
                    "budget_hours": 1,
                    "agent_class": "standard",
                    "task_ids": [tid],
                }
                units.append(unit)
            else:
                current_unit["task_ids"].append(tid)
            tasks.append(
                {
                    "id": tid,
                    "description": desc or f"Task {tid}",
                    "prerequisites": [],
                    "requirements": [],
                    "acceptance": "see spec.md and plan.md",
                    "expected_evidence": "verification output",
                }
            )
            initial_states[tid] = {
                "status": "completed" if completed else "open",
                "completed_sha": None,
                "evidence": {},
            }

    units = [u for u in units if u["task_ids"]]
    if not tasks or not units:
        raise PlanSchemaError("Source contains no recognizable Spec Kit tasks")

    total_budget = _total_hours(units)
    plan_dict: dict[str, Any] = {
        "schema_version": "speckit.plan.v1",
        "feature": feature,
        "title": title,
        "issue": issue,
        "workflow": workflow,
        "requirements": [],
        "milestones": [
            {
                "id": "v1.0",
                "title": title,
                "deliverable": title,
                "inspect": "see plan.md",
                "acceptance_cmd": "just test",
                "budget_hours": total_budget,
            }
        ],
        "units": units,
        "tasks": tasks,
    }
    parse_plan_dict(plan_dict)
    return plan_dict, initial_states


def convert_itree_tasks_md(
    source: str,
    feature: str,
    workflow: str = "owner-sdd",
) -> tuple[dict[str, Any], dict[str, dict[str, Any]]]:
    """Convert an itree-task-document:v1 or legacy plain-Markdown tasks.md into (plan_dict, initial_task_states)."""
    if START_MARKER not in source or END_MARKER not in source:
        return _convert_plain_markdown_tasks(source, feature=feature, workflow=workflow)

    header = source.split(START_MARKER, 1)[0]
    first_heading = next(
        (line.lstrip("# ").strip() for line in header.splitlines() if line.startswith("#")),
        feature,
    )
    title = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", first_heading)
    issue_match = GITHUB_ISSUE_RE.search(header)
    issue = f"{issue_match.group(1)}#{issue_match.group(2)}" if issue_match else None

    inner = source.split(START_MARKER, 1)[1].split(END_MARKER, 1)[0]
    lines = inner.splitlines()

    milestones: list[dict[str, Any]] = []
    units: list[dict[str, Any]] = []
    tasks: list[dict[str, Any]] = []
    initial_states: dict[str, dict[str, Any]] = {}
    req_ids_seen: list[str] = []

    current_milestone: dict[str, Any] | None = None
    current_unit: dict[str, Any] | None = None
    limits: dict[str, int] = {}

    def ensure_default_milestone() -> dict[str, Any]:
        nonlocal current_milestone
        if current_milestone is None:
            current_milestone = {
                "id": "v1.0",
                "title": title,
                "deliverable": title,
                "inspect": "see plan.md",
                "acceptance_cmd": "just test",
                "budget_hours": 1,
            }
            milestones.append(current_milestone)
        return current_milestone

    idx = 0
    while idx < len(lines):
        line = lines[idx]
        m_match = MILESTONE_RE.match(line)
        if m_match:
            current_unit = None
            current_milestone = {
                "id": m_match.group(1).strip(),
                "title": m_match.group(2).strip(),
                "deliverable": m_match.group(2).strip(),
                "inspect": "see plan.md",
                "acceptance_cmd": "just test",
                "budget_hours": 0,
            }
            milestones.append(current_milestone)
            idx += 1
            continue

        if current_milestone is not None and current_unit is None:
            if line.startswith("Deliverable:"):
                current_milestone["deliverable"] = line.partition(":")[2].strip() or current_milestone["title"]
                idx += 1
                continue
            if line.startswith("Inspect:"):
                current_milestone["inspect"] = line.partition(":")[2].strip() or "see plan.md"
                idx += 1
                continue
            if line.startswith("Acceptance:"):
                current_milestone["acceptance_cmd"] = line.partition(":")[2].strip() or "just test"
                idx += 1
                continue

        u_match = UNIT_RE.match(line)
        if u_match:
            ms = ensure_default_milestone()
            raw_num = u_match.group(1)
            base_id = f"U{int(raw_num):02d}" if raw_num.isdigit() else f"U{raw_num}"
            existing_ids = {u["id"] for u in units}
            unit_id = base_id
            suffix = 2
            while unit_id in existing_ids:
                unit_id = f"{base_id}_{suffix}"
                suffix += 1
            current_unit = {
                "id": unit_id,
                "milestone_id": ms["id"],
                "paths": [],
                "budget_hours": 1,
                "agent_class": "standard",
                "task_ids": [],
            }
            units.append(current_unit)
            idx += 1
            continue

        if current_unit is not None and line.startswith("Paths:"):
            raw_paths = line.partition(":")[2].strip()
            current_unit["paths"] = [p.strip() for p in raw_paths.split(",") if p.strip()]
            idx += 1
            continue

        if current_unit is not None and line.startswith("Focused preparation:"):
            if "focused_preparation" in current_unit:
                raise PlanSchemaError("Declare one focused preparation recipe per unit")
            current_unit["focused_preparation"] = line.partition(":")[2].strip()
            idx += 1
            continue

        b_match = BUDGET_RE.match(line)
        if current_unit is not None and b_match:
            current_unit["budget_hours"] = _hours(Decimal(b_match.group(1)))
            idx += 1
            continue

        if current_unit is not None and line.startswith("Token budget:"):
            limit = line.partition(":")[2].strip()
            if not re.fullmatch(r"[1-9][0-9]*", limit) or current_unit["id"] in limits:
                raise PlanSchemaError("Expected a single positive token budget")
            limits[current_unit["id"]] = int(limit)
            idx += 1
            continue

        t_match = TASK_HEAD_RE.match(line)
        if t_match:
            ms = ensure_default_milestone()
            if current_unit is None:
                unit_id = f"U{len(units) + 1:02d}"
                current_unit = {
                    "id": unit_id,
                    "milestone_id": ms["id"],
                    "paths": [],
                    "budget_hours": 1,
                    "agent_class": "standard",
                    "task_ids": [],
                }
                units.append(current_unit)

            tid = json.loads(t_match.group("raw"))
            completed = t_match.group("box").lower() == "x"
            fields: dict[str, Any] = {}
            idx += 1
            while idx < len(lines):
                c_match = CONT_RE.match(lines[idx])
                if not c_match:
                    break
                fields[c_match.group("key")] = json.loads(c_match.group("raw"))
                idx += 1

            if not isinstance(fields.get("prerequisites"), list):
                raise PlanSchemaError(f"{tid} requires an explicit list of prerequisites")
            prereqs: list[Any] = []
            for p in fields["prerequisites"]:
                q_match = QUALIFIED_RE.match(p)
                if q_match:
                    prereqs.append({"issue": q_match.group("issue"), "task": q_match.group("task")})
                else:
                    prereqs.append(p)

            reqs = list(fields.get("requirements", []))
            for req in reqs:
                if req not in req_ids_seen:
                    req_ids_seen.append(req)

            ev = fields.get("evidence", {})
            if isinstance(ev, dict) and "pending" in ev:
                expected_ev = str(ev["pending"])
                resolved_ev: dict[str, Any] = {}
            else:
                expected_ev = "recorded acceptance evidence"
                resolved_ev = ev if isinstance(ev, dict) else {}

            description = str(fields.get("description", ""))
            agent_match = re.search(r"Agent:\s*(open-standard|open-high|weaker|frontier)\b", description)
            if agent_match:
                current_unit["agent_class"] = agent_match.group(1)

            current_unit["task_ids"].append(tid)
            tasks.append(
                {
                    "id": tid,
                    "description": description or f"Task {tid}",
                    "prerequisites": prereqs,
                    "requirements": reqs,
                    "acceptance": str(fields.get("acceptance", "")) or "acceptance check passes",
                    "expected_evidence": expected_ev or "acceptance output",
                }
            )
            initial_states[tid] = {
                "status": "completed" if completed else "open",
                "completed_sha": None,
                "evidence": resolved_ev,
            }
            continue

        idx += 1

    by_id = {row["id"]: row for row in tasks}
    for unit in units:
        if unit["id"] in limits:
            if len(unit["task_ids"]) != 1:
                raise PlanSchemaError("An unqualified token budget requires one task")
            by_id[unit["task_ids"][0]]["token_budget"] = limits[unit["id"]]
    units = [u for u in units if u["task_ids"]]
    for ms in milestones:
        ms["budget_hours"] = _total_hours([u for u in units if u["milestone_id"] == ms["id"]])

    requirements = [
        {
            "id": rid,
            "statement": f"Requirement {rid} (see spec.md)",
            "acceptance": f"Verified by tasks referencing {rid}",
        }
        for rid in req_ids_seen
    ]

    plan_dict: dict[str, Any] = {
        "schema_version": "speckit.plan.v1",
        "feature": feature,
        "title": title,
        "issue": issue,
        "workflow": workflow,
        "requirements": requirements,
        "milestones": milestones,
        "units": units,
        "tasks": tasks,
    }
    parse_plan_dict(plan_dict)
    return plan_dict, initial_states
