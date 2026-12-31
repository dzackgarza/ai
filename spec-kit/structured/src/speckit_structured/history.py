"""The workflow index is a projection of a specific checkout's reachable commits."""
from __future__ import annotations

import os
import re
import subprocess
import sys
from pathlib import Path

from .checkout import _document, _receipts
from .plan import PlanDocument, PlanUnit, load_plan


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True, errors="surrogateescape")


def origin(directory: Path | None = None) -> str | None:
    proc = subprocess.run(["git", "remote", "get-url", "origin"], cwd=directory, text=True, capture_output=True)
    url = proc.stdout.strip().removesuffix("/").removesuffix(".git")
    match = re.fullmatch(r"(?:git@github\.com:|(?:ssh://git@|https://)github\.com/)([^/]+/[^/]+)", url)
    return match[1] if match else None


def projection(repo: str, plans: list[PlanDocument], revision: str) -> dict:
    if (origin() or "").lower() != repo.lower():
        raise ValueError(f"Run from the {repo} checkout")
    head = git("rev-parse", "HEAD").strip()
    if not revision or revision != head:
        raise ValueError("The plan revision must match HEAD")
    for plan in plans:
        if _document(git, head, "specs/" + plan.feature) != plan:
            raise ValueError(f"specs/{plan.feature}/plan.json must match the committed plan")
    indexed = _completions(plans, head)
    if git("rev-parse", "HEAD").strip() != head:
        raise ValueError("HEAD moved while indexing completion")
    return indexed


def _completions(plans: list[PlanDocument], revision: str) -> dict:
    if git("rev-parse", "--is-shallow-repository").strip() != "false":
        raise ValueError("Full history is required to index completion")
    documents = {"specs/" + plan.feature: plan for plan in plans}
    receipts, _ = _receipts(git, revision, documents)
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


def lacks(old: str, head: str) -> bool:
    """Whether the checkout misses an indexed revision that changed the task index."""
    if old == head:
        return False
    quiet = {"env": {**os.environ, "GIT_NO_LAZY_FETCH": "1"}, "stderr": subprocess.DEVNULL}
    if subprocess.run(["git", "cat-file", "-e", old + "^{commit}"], **quiet).returncode:
        return True
    if subprocess.run(["git", "merge-base", "--is-ancestor", old, head], **quiet).returncode == 0:
        return False
    return not unchanged(old, head)


def branches_with(revision: str) -> list[str]:
    """The remote-tracking branches of origin that contain a revision, as last fetched."""
    proc = subprocess.run(
        ["git", "for-each-ref", "--contains", revision, "--format=%(refname)", "refs/remotes/origin/"],
        env={**os.environ, "GIT_NO_LAZY_FETCH": "1"}, text=True, capture_output=True,
    )
    names = [name.removeprefix("refs/remotes/") for name in proc.stdout.split()]
    return [] if proc.returncode else [name for name in names if name != "origin/HEAD"]


def _where(old: str) -> str:
    names = branches_with(old)
    return f"{', '.join(names[:3])} contains it" if names else "no fetched branch of origin contains it"


def require_ancestor(old: str, head: str) -> None:
    if lacks(old, head):
        raise ValueError(f"Checkout lacks indexed revision {old} ({_where(old)}). Merge that revision first")


def verify_unit(repo: str, plan: PlanDocument, unit: PlanUnit, sha: str) -> tuple[str, dict]:
    head = git("rev-parse", "HEAD").strip()
    rows = projection(repo, [plan], head)[plan.feature]
    missing = [tid for tid in unit.task_ids if rows.get(tid, {}).get("completed_sha") != sha]
    if missing:
        raise ValueError(f"{sha} does not complete {repo}/{plan.feature} tasks {missing}")
    return head, rows


def note(message: str) -> None:
    print(f"speckit: {message}", file=sys.stderr)


def _names(rows: list[dict]) -> str:
    names = [row["feature"] for row in rows]
    return ", ".join(names[:5]) + (f" and {len(names) - 5} more" if len(names) > 5 else "")


def _fetch() -> tuple[set[str], str]:
    """Fetch the branches that origin holds now. Return their names and the default branch."""
    try:
        listed = subprocess.run(["git", "ls-remote", "--symref", "origin", "HEAD", "refs/heads/*"],
                                text=True, capture_output=True, check=True).stdout
        subprocess.run(["git", "fetch", "--quiet", "--no-tags", "origin", "+refs/heads/*:refs/remotes/origin/*"],
                       text=True, capture_output=True, check=True)
    except subprocess.CalledProcessError as exc:
        raise ValueError(f"Could not ask origin which branches it holds: {exc.stderr.strip()}") from exc
    default = re.search(r"(?m)^ref: refs/heads/(\S+)\tHEAD$", listed)
    if not default:
        raise ValueError("origin names no default branch")
    return {"origin/" + name for name in re.findall(r"(?m)\trefs/heads/(\S+)$", listed)}, "origin/" + default[1]


def siblings(store, repo: str, *, committed: bool) -> dict[tuple[str, str], PlanDocument]:
    """The indexed plans of this repository as the checkout has them, at HEAD or in its files.

    One change can divide the milestones of several features. The stored copies of the other
    features are then older than the change. A stored plan that this checkout lacks stays.
    """
    if origin() != repo:
        return {}
    head, top = (git("rev-parse", name).strip() for name in ("HEAD", "--show-toplevel"))
    found, missing = {}, {}
    for row in store.status(repo=repo):
        old, path = row["plan_sha"], "specs/" + row["feature"]
        if old not in missing:
            missing[old] = lacks(old, head)
        if missing[old]:
            continue
        try:
            if not committed:
                plan = load_plan(Path(top, path, "plan.json"))
            elif git("ls-tree", "--name-only", head, "--", path + "/plan.json").strip():
                plan = _document(git, head, path)
            else:
                continue
        except (OSError, ValueError):
            continue
        found[(repo, row["feature"])] = plan
    return found


def recover(store, repo: str, feature: str | None, rows: list[dict] | None = None) -> tuple[dict[str, str], bool]:
    """Replace each indexed revision that origin lost with the state of its default branch.

    An indexed commit can exist only in the workspace of one worker. Without this step it
    stops every other checkout of the repository. Return the reason for each feature that
    keeps a revision which this checkout lacks, and whether the index changed. The caller
    can supply the rows of the index that it has read already.
    """
    head = git("rev-parse", "HEAD").strip()
    lost: dict[str, list[dict]] = {}
    missing: dict[str, bool] = {}
    for row in store.status(repo=repo, feature=feature) if rows is None else rows:
        old = row["plan_sha"]
        if missing.setdefault(old, lacks(old, head) if old not in missing else False):
            lost.setdefault(old, []).append(row)
    if not lost:
        return {}, False
    held, default = _fetch()
    base = git("rev-parse", "refs/remotes/" + default).strip()
    kept = {}
    replaced = False
    for old, rows in lost.items():
        names = [name for name in branches_with(old) if name in held]
        if names:
            kept.update({row["feature"]: f"{names[0]} contains it" for row in rows})
            continue
        found = []
        for row in rows:
            path = "specs/" + row["feature"]
            if row["active_runs"]:
                run = row["active_runs"][0]
                kept[row["feature"]] = f"no branch of origin contains it, and {run['holder']} has an active lease"
            elif not git("ls-tree", "--name-only", base, "--", path + "/plan.json").strip():
                kept[row["feature"]] = f"no branch of origin contains it, and {default} has no plan of this feature"
            else:
                found.append((row, _document(git, base, path)))
        if not found:
            continue
        plans = [plan for _, plan in found]
        receipts = _completions(plans, base)
        store.index_plans(repo, base, plans, receipts=receipts, replaces=old)
        replaced = True
        reopened = sum(max(0, row["completed"] - len(receipts[plan.feature])) for row, plan in found)
        note(f"replaced indexed revision {old} of {repo}, which no branch of origin contains, "
             f"with {default} {base} for {_names([row for row, _ in found])}; "
             f"{reopened} completed tasks of the lost revision are open again")
    return kept, replaced


def refresh(store, repo: str, feature: str | None, *, rebuild: bool = False, reading: bool = False) -> None:
    """Refresh the local project's index when the checkout advances.

    A command that only reads shows the index of a revision that this checkout lacks.
    """
    if origin() != repo:
        return
    rows = store.status(repo=repo, feature=feature)
    kept, replaced = recover(store, repo, feature, rows)
    if replaced:
        rows = store.status(repo=repo, feature=feature)
    head = git("rev-parse", "HEAD").strip()
    plans = []
    changes = {}
    behind: dict[tuple[str, str], list[dict]] = {}
    for row in rows:
        old = row["plan_sha"]
        if old not in changes:
            changes[old] = "lacks" if lacks(old, head) else "same" if old == head or unchanged(old, head) else "new"
        if changes[old] == "lacks":
            behind.setdefault((old, kept.get(row["feature"]) or _where(old)), []).append(row)
            continue
        if changes[old] == "same" and not rebuild:
            continue
        path = "specs/" + row["feature"]
        if not git("ls-tree", "--name-only", head, "--", path + "/plan.json").strip():
            raise ValueError(f"Missing committed plan for {path}")
        plans.append(_document(git, head, path))
    for (old, why), rows in behind.items():
        message = f"this checkout lacks indexed revision {old} of {_names(rows)} ({why})"
        if not reading:
            raise ValueError(f"{message}. Merge that revision first")
        note(f"{message}; the shared index is shown")
    if plans:
        store.index_plans(repo, head, plans)
        for cycle in store.milestone_cycles({(repo, plan.feature): plan for plan in plans}):
            note(cycle)
