"""Inspect a checkout without a prior run, a saved cursor, or a network call."""

from __future__ import annotations

import re
import subprocess
from collections.abc import Callable
from functools import lru_cache
from pathlib import Path
from typing import Any

from . import prior
from .plan import CrossRepoRef, PlanDocument, PlanTask, parse_plan_json


def _contract(task: PlanTask) -> tuple:
    """Only changes to what the task requires reopen completed work."""
    return (task.id, task.description, task.prerequisites, task.requirements,
            task.acceptance, task.expected_evidence)


def original_checklist(git: Callable[..., str], path: str, head: str) -> tuple[str, str, str] | None:
    """Find the last authored checklist, including a migration staged for the first time."""
    source = f"{path}/tasks.md"
    intro = git("log", "-1", "--diff-filter=A", "--format=%H", head, "--", f"{path}/plan.json").strip()
    if intro and not git("show", "-s", "--format=%P", intro).strip():
        return None
    parent = intro + "^" if intro else head
    if not git("ls-tree", "--name-only", parent, "--", source).strip():
        return None
    old = git("show", f"{parent}:{source}")
    if old.startswith("<!-- GENERATED") or not re.search(r"(?m)^\s*- \[[xX]\]", old):
        return None
    return intro, parent, old


def imported_completions(plan: PlanDocument, old: str) -> dict[str, dict[str, Any]]:
    """Only identical tasks can inherit a historical completion or its evidence."""
    from .convert import convert_itree_tasks_md
    from .plan import parse_plan_dict

    data, seeds = convert_itree_tasks_md(old, feature=plan.feature, workflow=plan.workflow)
    current = {task.id: _contract(task) for task in plan.tasks}
    return {t.id: seeds[t.id] for t in parse_plan_dict(data).tasks
            if seeds[t.id]["status"] == "completed" and _contract(t) == current.get(t.id)}


def _document(git: Callable[..., str], revision: str, path: str) -> PlanDocument:
    doc = parse_plan_json(git("show", f"{revision}:{path}/plan.json"))
    if path != f"specs/{doc.feature}":
        raise ValueError(f"Feature mismatch in {path}/plan.json")
    return doc


def _receipts(
    git: Callable[..., str], head: str, plans: dict[str, PlanDocument], selected: str | None = None,
) -> tuple[dict[tuple[str, str], dict[str, Any]], list[str]]:
    tasks = {(p, t.id): t for p, plan in plans.items() for t in plan.tasks}

    @lru_cache(maxsize=128)
    def document(revision: str, path: str) -> PlanDocument:
        return _document(git, revision, path)

    fmt = "%H%x00%(trailers:key=Spec-Kit-Feature,valueonly)%x00%(trailers:key=Spec-Kit-Tasks,valueonly)%x00%(trailers:key=Spec-Kit-Step,valueonly)%x00%B"
    records = git("log", "--topo-order", "-z", "--format=" + fmt, "--extended-regexp",
                  "--grep=^Spec-Kit-Tasks:|^This reverts commit ", head).split("\0")
    reverted: set[str] = set()
    evidence: dict[tuple[str, str], dict[str, Any]] = {}
    ambiguous = []
    for i in range(0, len(records)-1, 5):
        sha, owner, names, step, message = records[i:i+5]
        if sha in reverted:
            continue
        undo = re.search(r"(?m)^This reverts commit ([0-9a-f]{40,64})\.", message)
        if undo:
            reverted.add(undo.group(1))
            continue
        if step.strip().split(":")[-1] != "git-commit-execute" or not names.strip():
            continue
        ids = [s.strip() for s in names.split(",")]
        if not all(re.fullmatch(r"T\d+[a-z]?", t) for t in ids):
            continue
        path = owner.strip().rstrip("/")
        if not path:
            changed = git("diff-tree", "--root", "--no-commit-id", "-r", "-z", "--name-only", sha)
            owners = {str(Path(f).parent) for f in changed.split("\0")
                      if re.fullmatch(r"specs/[^/]+/(tasks\.md|plan\.json)", f)}
            if len(owners) != 1:
                ambiguous.append(sha)
                continue
            path = owners.pop()
        if path not in plans or (selected and path != selected and not plans[path].issue):
            continue
        at_commit = git("ls-tree", "--name-only", sha, "--", f"{path}/plan.json").strip()
        if not at_commit:
            continue
        prior = {t.id: t for t in document(sha, path).tasks}
        for tid in ids:
            key = path, tid
            if key in tasks and tid in prior and _contract(prior[tid]) == _contract(tasks[key]):
                evidence.setdefault(key, {"status": "completed", "commit": sha})

    for path, plan in plans.items():
        if all((path, t.id) in evidence for t in plan.tasks):
            continue
        source = f"{path}/tasks.md"
        original = original_checklist(git, path, head)
        if original is None:
            continue
        intro, parent, old = original
        try:
            seeds = imported_completions(plan, old)
        except ValueError:
            ambiguous.append(intro)
            continue
        checked = {tid for tid in seeds if (path, tid) not in evidence}
        if not checked:
            continue
        blame = git("blame", "--line-porcelain", parent, "--", source)
        for match in re.finditer(r"(?m)^([0-9a-f]{40,64}) \d+ \d+(?: \d+)?\n(?:[^\t\n].*\n)*^\t *- \[[xX]\] (?:\*\*)?(T\d+[a-z]?)\b", blame):
            sha, tid = match.groups()
            if tid in checked and sha not in reverted:
                evidence[path, tid] = {**seeds[tid], "commit": sha}

    return evidence, ambiguous


def completion_states(root: Path, plan: PlanDocument) -> dict[str, dict[str, Any]]:
    """Recover a proposed plan's unchanged work from the same Git receipts used by next_work."""
    def git(*args: str) -> str:
        return subprocess.check_output(["git", *args], cwd=root, text=True, errors="surrogateescape")

    path = f"specs/{plan.feature}"
    receipts, _ = _receipts(git, git("rev-parse", "HEAD").strip(), {path: plan})
    return {tid: row for (_, tid), row in receipts.items()}


def next_work(feature: str | None = None) -> dict[str, Any]:
    """Use actual trailers and the last original checklist. Ignore prose and generated views."""
    root = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())

    def git(*args: str) -> str:
        return subprocess.check_output(["git", *args], cwd=root, text=True, errors="surrogateescape")

    head = git("rev-parse", "HEAD").strip()
    paths = sorted(p for p in git("ls-tree", "-rz", "--name-only", head, "--", "specs").split("\0")
                   if re.fullmatch(r"specs/[^/]+/plan\.json", p))
    selected = feature.removesuffix("/plan.json").rstrip("/") if feature else None
    if selected and f"{selected}/plan.json" not in paths:
        raise ValueError(f"No committed plan for {feature}")
    if not paths:
        raise ValueError("No committed feature plans")

    plans = {p.removesuffix("/plan.json"): _document(git, head, p.removesuffix("/plan.json")) for p in paths}
    tasks = {(p, t.id): t for p, plan in plans.items() for t in plan.tasks}
    issue_tasks: dict[tuple[str, str], list[str]] = {}
    for path, plan in plans.items():
        if plan.issue:
            for task in plan.tasks:
                issue_tasks.setdefault((plan.issue.lower(), task.id), []).append(path)

    receipts, ambiguous = _receipts(git, head, plans, selected)
    evidence = {key: row["commit"] for key, row in receipts.items()}
    changes = [line for line in git("--no-optional-locks", "status", "--porcelain=v1", "-z", "--no-renames",
                                    "--untracked-files=all").split("\0") if line]
    dirty = {line[3:] for line in changes}
    views = {f"{p}/tasks.md" for p in plans}
    owners_by_file: dict[str, list[tuple[str, str]]] = {}
    short = git("rev-parse", "--is-shallow-repository").strip() == "true"
    result = []
    for path, plan in plans.items():
        if selected and path != selected:
            continue
        if path + "/plan.json" in dirty:
            raise ValueError(f"{path}/plan.json differs from HEAD. Inspect the plan diff first.")
        done = {t.id: evidence[path, t.id] for t in plan.tasks if (path, t.id) in evidence}
        ready, touched, blocked = [], [], []
        contract = {t["id"]: t for t in plan.to_dict()["tasks"]}
        for unit in plan.units:
            remaining = [tid for tid in unit.task_ids if tid not in done]
            if not remaining:
                continue
            missing = []
            for tid in remaining:
                for dep in tasks[path, tid].prerequisites:
                    if isinstance(dep, CrossRepoRef):
                        providers = issue_tasks.get((dep.issue.lower(), dep.task), [])
                        if len(providers) != 1 or (providers[0], dep.task) not in evidence:
                            missing.append(dep.format())
                    elif dep not in done and dep not in unit.task_ids:
                        missing.append(dep)
            missing.extend(f"search record of {tid}" for tid in prior.unsearched(plan, unit, done))
            edits = []
            if dirty and unit.paths:
                for pattern in unit.paths:
                    pattern = pattern.removeprefix(":(glob)").rstrip("/")
                    if pattern:
                        edits.extend(f for f in dirty - views if f == pattern or f.startswith(pattern + "/")
                                     or Path(f).match(pattern))
            row = {"unit": unit.id, "tasks": remaining, "paths": list(unit.paths),
                   "milestone": unit.milestone_id, "unmet": sorted(set(missing)),
                   "edits": sorted(set(edits))}
            if edits:
                for name in set(edits):
                    owners_by_file.setdefault(name, []).append((path, unit.id))
                touched.append(row)
            if missing:
                blocked.append(row)
            else:
                ready.append(row)
        candidates = touched + ([] if any(not r["unmet"] for r in touched) else ready[:1])
        for row in candidates:
            row["contract"] = [contract[tid] for tid in row["tasks"]]
            row["formalization_search"] = prior.records(plan, row["tasks"])
            row["acceptance_cmd"] = next(m.acceptance_cmd for m in plan.milestones
                                        if m.id == row["milestone"])
        result.append({"feature": path, "workflow": plan.workflow, "total": len(plan.tasks),
                       "task_commits": done, "inspect": candidates,
                       "ready": [r["unit"] for r in ready],
                       "blocked": {r["unit"]: r["unmet"] for r in blocked}})
    return {"root": str(root), "head": head, "shallow": short, "features": result,
            "unassigned_commits": ambiguous, "changes": changes,
            "shared_paths": {p: units for p, units in owners_by_file.items() if len(units) > 1},
            "unmatched_paths": sorted(dirty - owners_by_file.keys())}
