"""Strictly one-way human renderers (Markdown, Graphviz DOT, Mermaid, workstreams board)."""

from __future__ import annotations

import json
from typing import Any

from .plan import CrossRepoRef, PlanDocument


def _format_prereq(prereq: str | CrossRepoRef) -> str:
    return prereq.format() if isinstance(prereq, CrossRepoRef) else prereq


def render_tasks_markdown(
    plan: PlanDocument, states: dict[str, dict[str, Any]] | None = None
) -> str:
    state_map = states or {}
    task_map = {t.id: t for t in plan.tasks}
    units_by_milestone: dict[str, list[Any]] = {}
    for unit in plan.units:
        units_by_milestone.setdefault(unit.milestone_id, []).append(unit)

    title = f"# {plan.title}"
    if plan.issue:
        repo, number = plan.issue.rsplit("#", 1)
        title += f" [{plan.issue}](https://github.com/{repo}/issues/{number})"
    lines: list[str] = [
        title,
        "<!-- GENERATED FROM plan.json — DO NOT EDIT -->",
        "",
        f"- **Feature:** `{plan.feature}`",
        f"- **Workflow:** `{plan.workflow}`",
        "",
        "<!-- itree-task-document:v1:start -->",
    ]
    order = {task.id: index for index, task in enumerate(plan.tasks)}
    for milestone in plan.milestones:
        lines.append(f"## Milestone {milestone.id}: {milestone.title}")
        lines.append(f"Deliverable: {milestone.deliverable}")
        lines.append(f"Inspect: {milestone.inspect}")
        lines.append(f"Acceptance: {milestone.acceptance_cmd}")
        lines.append("")
        for unit in units_by_milestone.get(milestone.id, []):
            lines.append(f"### Unit {unit.id}: {', '.join(unit.task_ids)}")
            if unit.paths:
                lines.append(f"Paths: {', '.join(unit.paths)}")
            lines.append(f"Budget: {unit.budget_hours}h")
            for tid in unit.task_ids:
                limit = task_map[tid].token_budget
                if limit is not None:
                    qualifier = f" ({tid})" if len(unit.task_ids) > 1 else ""
                    lines.append(f"Token budget{qualifier}: {limit}")
            if unit.focused_preparation:
                lines.append(f"Focused preparation: {unit.focused_preparation}")
            agent = f"Agent: {unit.agent_class}"
            if not (unit.id.isdecimal() and all(
                f"{agent}." in task_map[tid].description for tid in unit.task_ids
            )):
                lines.append(agent)
            for tid in unit.task_ids:
                task = task_map[tid]
                state = state_map.get(tid, {})
                st = state.get("status", "open")
                box = "x" if st == "completed" else " "
                resolved = (state.get("evidence") or {}).get("resolved")
                evidence = ({"resolved": resolved} if st == "completed" and resolved
                            else {"pending": task.expected_evidence})
                lines.append(f"- [{box}] {tid} id = {json.dumps(tid)}")
                fields = {
                    "order": order[tid],
                    "prerequisites": [_format_prereq(p) for p in task.prerequisites],
                    "requirements": task.requirements,
                    "evidence": evidence,
                    "goals": [],
                    "description": task.description,
                    "acceptance": task.acceptance,
                }
                for name, value in fields.items():
                    lines.append(f"    {name} = {json.dumps(value, ensure_ascii=False, sort_keys=name == 'evidence')}")
            lines.append("")
    lines.append("<!-- itree-task-document:v1:end -->")
    return "\n".join(lines).rstrip() + "\n"


def render_graph_dot(
    plan: PlanDocument, states: dict[str, dict[str, Any]] | None = None
) -> str:
    state_map = states or {}
    colors = {
        "completed": "#c8e6c9",
        "in_progress": "#fff9c4",
        "blocked": "#ffcdd2",
        "open": "#eceff1",
    }
    lines = [f"digraph {json.dumps(plan.feature)} {{", "  rankdir=LR;", "  node [shape=box, style=filled];"]
    for task in plan.tasks:
        st = state_map.get(task.id, {}).get("status", "open")
        fill = colors.get(st, "#eceff1")
        lines.append(f"  {json.dumps(task.id)} [fillcolor={json.dumps(fill)}];")
    for task in plan.tasks:
        for prereq in task.prerequisites:
            src = prereq.format() if isinstance(prereq, CrossRepoRef) else prereq
            if isinstance(prereq, CrossRepoRef):
                lines.append(f"  {json.dumps(src)} [shape=ellipse, style=dashed];")
            lines.append(f"  {json.dumps(src)} -> {json.dumps(task.id)};")
    lines.append("}")
    return "\n".join(lines) + "\n"


def render_graph_mermaid(
    plan: PlanDocument, states: dict[str, dict[str, Any]] | None = None
) -> str:
    state_map = states or {}
    lines = ["flowchart TD"]
    for task in plan.tasks:
        st = state_map.get(task.id, {}).get("status", "open")
        mark = "done" if st == "completed" else st
        label = f"{task.id} ({mark})"
        lines.append(f'  {task.id}["{label}"]')
    ext_index = 0
    ext_nodes: dict[str, str] = {}
    for task in plan.tasks:
        for prereq in task.prerequisites:
            if isinstance(prereq, CrossRepoRef):
                key = prereq.format()
                if key not in ext_nodes:
                    ext_index += 1
                    node_id = f"EXT_{ext_index}"
                    ext_nodes[key] = node_id
                    lines.append(f'  {node_id}(["{key}"])')
                lines.append(f"  {ext_nodes[key]} --> {task.id}")
            else:
                lines.append(f"  {prereq} --> {task.id}")
    return "\n".join(lines) + "\n"


def render_workstreams_markdown(status_rows: list[dict[str, Any]]) -> str:
    lines = [
        "<!-- GENERATED FROM workflow database — DO NOT EDIT -->",
        "",
        "# Workstreams",
        "",
        "| Repo | Feature | Issue | Progress | Ready units | Active runs |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for row in status_rows:
        issue = row.get("issue") or "-"
        progress = f"{row['completed']}/{row['total']}"
        ready = ", ".join(row.get("ready_units", [])) or "-"
        active = ", ".join(
            f"{r['unit_id']} ({r['holder']})" for r in row.get("active_runs", [])
        ) or "-"
        lines.append(
            f"| `{row['repo']}` | `{row['feature']}` | {issue} | {progress} | {ready} | {active} |"
        )
    return "\n".join(lines) + "\n"
