"""The workflow index is a projection of a specific checkout's reachable commits."""
from __future__ import annotations

import re
import subprocess

from .checkout import _document, _receipts
from .plan import PlanDocument, PlanUnit


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True, errors="surrogateescape")


def origin() -> str | None:
    proc = subprocess.run(["git", "remote", "get-url", "origin"], text=True, capture_output=True)
    url = proc.stdout.strip().removesuffix("/").removesuffix(".git")
    match = re.fullmatch(r"(?:git@github\.com:|(?:ssh://git@|https://)github\.com/)([^/]+/[^/]+)", url)
    return match[1] if match else None


def projection(repo: str, plans: list[PlanDocument], revision: str) -> dict:
    if (origin() or "").lower() != repo.lower():
        raise ValueError(f"Run from the {repo} checkout")
    head = git("rev-parse", "HEAD").strip()
    if git("rev-parse", "--is-shallow-repository").strip() != "false":
        raise ValueError("Full history is required to index completion")
    if not revision or revision != head:
        raise ValueError("The plan revision must match HEAD")
    documents = {"specs/" + plan.feature: plan for plan in plans}
    for path, plan in documents.items():
        if _document(git, head, path) != plan:
            raise ValueError(f"{path}/plan.json must match the committed plan")
    receipts, _ = _receipts(git, head, documents)
    if git("rev-parse", "HEAD").strip() != head:
        raise ValueError("HEAD moved while indexing completion")
    indexed = {plan.feature: {} for plan in plans}
    for (path, tid), row in receipts.items():
        indexed[documents[path].feature][tid] = dict(row, completed_sha=row["commit"])
    return indexed


def unchanged(old: str, head: str) -> bool:
    """A documentation or implementation-only commit leaves the task index intact."""
    return not git("diff", "--name-only", old, head, "--", ":(glob)specs/*/plan.json").strip() and not git(
        "log", "-1", "--format=%H", "--extended-regexp",
        "--grep=^Spec-Kit-Tasks:|^This reverts commit ", old + "..." + head,
    ).strip()


def require_ancestor(old: str, head: str) -> None:
    if old != head and subprocess.run(
        ["git", "merge-base", "--is-ancestor", old, head], stderr=subprocess.DEVNULL
    ).returncode:
        if not unchanged(old, head):
            raise ValueError(f"Checkout lacks indexed revision {old}")


def verify_unit(repo: str, plan: PlanDocument, unit: PlanUnit, sha: str) -> tuple[str, dict]:
    head = git("rev-parse", "HEAD").strip()
    rows = projection(repo, [plan], head)[plan.feature]
    missing = [tid for tid in unit.task_ids if rows.get(tid, {}).get("completed_sha") != sha]
    if missing:
        raise ValueError(f"{sha} does not complete {repo}/{plan.feature} tasks {missing}")
    return head, rows


def refresh(store, repo: str, feature: str | None, *, rebuild: bool = False) -> None:
    """Refresh the local project's index when the checkout advances."""
    if origin() != repo:
        return
    head = git("rev-parse", "HEAD").strip()
    plans = []
    changes = {}
    for row in store.status(repo=repo, feature=feature):
        old = row["plan_sha"]
        if not rebuild:
            if old not in changes:
                changes[old] = old != head and not unchanged(old, head)
            if not changes[old]:
                continue
        require_ancestor(old, head)
        path = "specs/" + row["feature"]
        if not git("ls-tree", "--name-only", head, "--", path + "/plan.json").strip():
            raise ValueError(f"Missing committed plan for {path}")
        plans.append(_document(git, head, path))
    if plans:
        store.index_plans(repo, head, plans)
