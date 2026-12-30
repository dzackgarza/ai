"""Canonical speckit.plan.v1 data model, JSON parser, and DAG validator."""

from __future__ import annotations

import json
import math
import re
from collections import deque
from dataclasses import dataclass
from pathlib import Path
from typing import Any

from . import prior

TASK_ID_RE = re.compile(r"^T[0-9]+[a-z]?$")
ISSUE_REF_RE = re.compile(r"^[^/\s#]+/[^/\s#]+#[1-9][0-9]*$")
VALID_AGENT_CLASSES = frozenset({"standard", "open-standard", "open-high", "weaker", "frontier"})


class PlanValidationError(ValueError):
    """Base error for invalid speckit.plan.v1 documents."""


class PlanSchemaError(PlanValidationError):
    """Raised when the JSON structure violates speckit.plan.v1."""


class PlanIntegrityError(PlanValidationError):
    """Raised when IDs, references, or unit memberships are inconsistent."""


class PlanCycleError(PlanValidationError):
    """Raised when the task DAG or induced unit DAG contains a cycle."""


@dataclass(frozen=True)
class CrossRepoRef:
    issue: str
    task: str

    def format(self) -> str:
        return f"{self.issue}:{self.task}"


TaskPrereq = str | CrossRepoRef


@dataclass(frozen=True)
class PlanRequirement:
    id: str
    statement: str
    acceptance: str


@dataclass(frozen=True)
class PlanMilestone:
    id: str
    title: str
    deliverable: str
    inspect: str
    acceptance_cmd: str
    budget_hours: int | float


@dataclass(frozen=True)
class PlanUnit:
    id: str
    milestone_id: str
    paths: tuple[str, ...]
    budget_hours: int | float
    agent_class: str
    task_ids: tuple[str, ...]
    focused_preparation: str | None = None


@dataclass(frozen=True)
class PlanTask:
    id: str
    description: str
    prerequisites: tuple[TaskPrereq, ...]
    requirements: tuple[str, ...]
    acceptance: str
    expected_evidence: str
    token_budget: int | None = None


@dataclass(frozen=True)
class PlanDocument:
    schema_version: str
    feature: str
    title: str
    issue: str | None
    workflow: str
    requirements: tuple[PlanRequirement, ...]
    milestones: tuple[PlanMilestone, ...]
    units: tuple[PlanUnit, ...]
    tasks: tuple[PlanTask, ...]
    formalization_search: dict[str, Any] | None = None

    def to_dict(self) -> dict[str, Any]:
        return {
            "schema_version": self.schema_version,
            "feature": self.feature,
            "title": self.title,
            "issue": self.issue,
            "workflow": self.workflow,
            "requirements": [
                {"id": r.id, "statement": r.statement, "acceptance": r.acceptance}
                for r in self.requirements
            ],
            "milestones": [
                {
                    "id": m.id,
                    "title": m.title,
                    "deliverable": m.deliverable,
                    "inspect": m.inspect,
                    "acceptance_cmd": m.acceptance_cmd,
                    "budget_hours": m.budget_hours,
                }
                for m in self.milestones
            ],
            "units": [
                {
                    "id": u.id,
                    "milestone_id": u.milestone_id,
                    "paths": list(u.paths),
                    "budget_hours": u.budget_hours,
                    "agent_class": u.agent_class,
                    "task_ids": list(u.task_ids),
                    **({"focused_preparation": u.focused_preparation} if u.focused_preparation else {}),
                }
                for u in self.units
            ],
            "tasks": [
                {
                    "id": t.id,
                    "description": t.description,
                    "prerequisites": [
                        {"issue": p.issue, "task": p.task} if isinstance(p, CrossRepoRef) else p
                        for p in t.prerequisites
                    ],
                    "requirements": list(t.requirements),
                    "acceptance": t.acceptance,
                    "expected_evidence": t.expected_evidence,
                    **({"token_budget": t.token_budget} if t.token_budget is not None else {}),
                }
                for t in self.tasks
            ],
            **({"formalization_search": self.formalization_search} if self.formalization_search else {}),
        }


def _nonempty_str(obj: dict[str, Any], key: str) -> str:
    val = obj.get(key)
    if not isinstance(val, str) or not val:
        raise PlanSchemaError(f"Expected non-empty string for {key!r}")
    return val


def _hours(obj: dict[str, Any]) -> int | float:
    val = obj.get("budget_hours")
    if type(val) is int and val > 0:
        return val
    if isinstance(val, float) and math.isfinite(val) and val > 0:
        return val
    raise PlanSchemaError("Expected a positive finite number for budget_hours")


def _check_acyclic(
    nodes: list[str], edges: list[tuple[str, str]], kind: str,
    members: dict[str, tuple[str, ...]] | None = None,
) -> None:
    indegree: dict[str, int] = {n: 0 for n in nodes}
    adj: dict[str, list[str]] = {n: [] for n in nodes}
    for src, dst in edges:
        adj[src].append(dst)
        indegree[dst] += 1
    queue = deque(n for n in nodes if indegree[n] == 0)
    visited = 0
    while queue:
        cur = queue.popleft()
        visited += 1
        for nxt in adj[cur]:
            indegree[nxt] -= 1
            if indegree[nxt] == 0:
                queue.append(nxt)
    if visited != len(nodes):
        cyclic = [n for n in nodes if indegree[n] > 0]
        if members is not None:
            cyclic = [f"{n} ({', '.join(members[n])})" for n in cyclic]
        raise PlanCycleError(f"{kind} cycle involving {', '.join(cyclic)}")


def _unique(items: list[str], kind: str) -> set[str]:
    seen: set[str] = set()
    for item in items:
        if item in seen:
            raise PlanIntegrityError(f"Duplicate {kind} id: {item}")
        seen.add(item)
    return seen


def _parse_prereq(raw: Any) -> TaskPrereq:
    if isinstance(raw, str):
        if not TASK_ID_RE.fullmatch(raw):
            raise PlanSchemaError(f"Invalid local prerequisite id: {raw!r}")
        return raw
    if isinstance(raw, dict) and set(raw) == {"issue", "task"}:
        issue = raw["issue"]
        task = raw["task"]
        if not isinstance(issue, str) or not ISSUE_REF_RE.fullmatch(issue):
            raise PlanSchemaError(f"Invalid cross-repo issue ref: {issue!r}")
        if not isinstance(task, str) or not TASK_ID_RE.fullmatch(task):
            raise PlanSchemaError(f"Invalid cross-repo task id: {task!r}")
        return CrossRepoRef(issue=issue, task=task)
    raise PlanSchemaError(f"Invalid prerequisite entry: {raw!r}")


def parse_plan_dict(raw: dict[str, Any]) -> PlanDocument:
    if raw.get("schema_version") != "speckit.plan.v1":
        raise PlanSchemaError(f"Unsupported schema_version: {raw.get('schema_version')!r}")

    issue = raw.get("issue")
    if issue is not None:
        if not isinstance(issue, str) or not ISSUE_REF_RE.fullmatch(issue):
            raise PlanSchemaError(f"Invalid issue reference: {issue!r}")

    raw_reqs = raw.get("requirements")
    raw_milestones = raw.get("milestones")
    raw_units = raw.get("units")
    raw_tasks = raw.get("tasks")
    if not (
        isinstance(raw_reqs, list)
        and isinstance(raw_milestones, list)
        and isinstance(raw_units, list)
        and isinstance(raw_tasks, list)
    ):
        raise PlanSchemaError("requirements, milestones, units, and tasks must be lists")

    requirements = tuple(
        PlanRequirement(
            id=_nonempty_str(r, "id"),
            statement=_nonempty_str(r, "statement"),
            acceptance=_nonempty_str(r, "acceptance"),
        )
        for r in raw_reqs
    )
    milestones = tuple(
        PlanMilestone(
            id=_nonempty_str(m, "id"),
            title=_nonempty_str(m, "title"),
            deliverable=_nonempty_str(m, "deliverable"),
            inspect=_nonempty_str(m, "inspect"),
            acceptance_cmd=_nonempty_str(m, "acceptance_cmd"),
            budget_hours=_hours(m),
        )
        for m in raw_milestones
    )
    if not milestones:
        raise PlanSchemaError("Plan must define at least one milestone")

    units: list[PlanUnit] = []
    for u in raw_units:
        agent_class = u.get("agent_class", "standard")
        if agent_class not in VALID_AGENT_CLASSES:
            raise PlanSchemaError(f"Invalid agent_class: {agent_class!r}")
        paths = u.get("paths")
        preparation = _nonempty_str(u, "focused_preparation") if "focused_preparation" in u else None
        if preparation and not re.fullmatch(r"just [^\s=-][^\r\n]*", preparation):
            raise PlanSchemaError("Focused preparation must name a just recipe on one line")
        task_ids = u.get("task_ids")
        if not isinstance(paths, list) or not all(isinstance(p, str) and p for p in paths):
            raise PlanSchemaError("Unit paths must be a list of non-empty strings")
        if not isinstance(task_ids, list) or not task_ids:
            raise PlanSchemaError("Unit task_ids must be a non-empty list")
        for tid in task_ids:
            if not isinstance(tid, str) or not TASK_ID_RE.fullmatch(tid):
                raise PlanSchemaError(f"Invalid task id in unit: {tid!r}")
        units.append(
            PlanUnit(
                id=_nonempty_str(u, "id"),
                milestone_id=_nonempty_str(u, "milestone_id"),
                paths=tuple(paths),
                budget_hours=_hours(u),
                agent_class=agent_class,
                task_ids=tuple(task_ids),
                focused_preparation=preparation,
            )
        )
    if not units:
        raise PlanSchemaError("Plan must define at least one unit")

    tasks: list[PlanTask] = []
    for t in raw_tasks:
        tid = _nonempty_str(t, "id")
        if not TASK_ID_RE.fullmatch(tid):
            raise PlanSchemaError(f"Invalid task id: {tid!r}")
        prereqs_raw = t.get("prerequisites")
        reqs_raw = t.get("requirements")
        if not isinstance(prereqs_raw, list) or not isinstance(reqs_raw, list):
            raise PlanSchemaError("Task prerequisites and requirements must be lists")
        limit = t.get("token_budget")
        if "token_budget" in t and (type(limit) is not int or limit <= 0):
            raise PlanSchemaError(f"{tid} requires a positive integer token_budget")
        tasks.append(
            PlanTask(
                id=tid,
                description=_nonempty_str(t, "description"),
                prerequisites=tuple(_parse_prereq(p) for p in prereqs_raw),
                requirements=tuple(str(r) for r in reqs_raw),
                acceptance=_nonempty_str(t, "acceptance"),
                expected_evidence=_nonempty_str(t, "expected_evidence"),
                token_budget=limit,
            )
        )
    if not tasks:
        raise PlanSchemaError("Plan must define at least one task")

    plan = PlanDocument(
        schema_version="speckit.plan.v1",
        feature=_nonempty_str(raw, "feature"),
        title=_nonempty_str(raw, "title"),
        issue=issue,
        workflow=_nonempty_str(raw, "workflow"),
        requirements=requirements,
        milestones=milestones,
        units=tuple(units),
        tasks=tuple(tasks),
        formalization_search=raw.get("formalization_search"),
    )
    if "formalization_search" in raw:
        found = prior.problems(raw["formalization_search"], {t.id for t in tasks})
        if found:
            raise PlanIntegrityError("; ".join(found))
    validate_plan_integrity(plan)
    return plan


def validate_plan_integrity(plan: PlanDocument) -> None:
    req_ids = _unique([r.id for r in plan.requirements], "requirement")
    milestone_ids = _unique([m.id for m in plan.milestones], "milestone")
    unit_ids = _unique([u.id for u in plan.units], "unit")
    task_ids = _unique([t.id for t in plan.tasks], "task")

    task_to_unit: dict[str, str] = {}
    for unit in plan.units:
        if unit.milestone_id not in milestone_ids:
            raise PlanIntegrityError(
                f"Unit {unit.id} references unknown milestone {unit.milestone_id}"
            )
        for tid in unit.task_ids:
            if tid not in task_ids:
                raise PlanIntegrityError(f"Unit {unit.id} references unknown task {tid}")
            if tid in task_to_unit:
                raise PlanIntegrityError(
                    f"Task {tid} belongs to both {task_to_unit[tid]} and {unit.id}"
                )
            task_to_unit[tid] = unit.id

    unassigned = sorted(task_ids - set(task_to_unit))
    if unassigned:
        raise PlanIntegrityError(f"Unassigned tasks not in any unit: {', '.join(unassigned)}")

    task_edges: list[tuple[str, str]] = []
    unit_edges_set: set[tuple[str, str]] = set()
    for task in plan.tasks:
        for req in task.requirements:
            if req_ids and req not in req_ids:
                raise PlanIntegrityError(f"Task {task.id} references unknown requirement {req}")
        for prereq in task.prerequisites:
            if isinstance(prereq, str):
                if prereq not in task_ids:
                    raise PlanIntegrityError(
                        f"Task {task.id} references missing prerequisite {prereq}"
                    )
                if prereq == task.id:
                    raise PlanCycleError(f"Task {task.id} depends on itself")
                task_edges.append((prereq, task.id))
                dep_unit = task_to_unit[prereq]
                cur_unit = task_to_unit[task.id]
                if dep_unit != cur_unit:
                    unit_edges_set.add((dep_unit, cur_unit))

    _check_acyclic(sorted(task_ids), task_edges, "Task")
    _check_acyclic(sorted(unit_ids), sorted(unit_edges_set), "Unit", {u.id: u.task_ids for u in plan.units})


def parse_plan_json(source: str) -> PlanDocument:
    parsed = json.loads(source)
    if not isinstance(parsed, dict):
        raise PlanSchemaError("Plan JSON root must be an object")
    return parse_plan_dict(parsed)


def load_plan(path: Path) -> PlanDocument:
    return parse_plan_json(path.read_text(encoding="utf-8"))
