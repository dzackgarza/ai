"""Transactional workflow state store (PostgreSQL workflow.* schema and SQLite fallback)."""

from __future__ import annotations

import hashlib
import json
import os
import sqlite3
import uuid
from collections.abc import Iterable, Iterator
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Any

import psycopg

from . import history, milestones, prior, register
from .plan import PlanDocument, PlanUnit, parse_plan_dict

VALID_OUTCOMES = frozenset({"accepted", "rejected", "needs_changes"})
REVIEWED_WORKFLOWS = frozenset({"owner-sdd"})
LEASE_REVISION = 2
"""The shared store refuses a lease from a client below its required revision. Revision 2 admits a unit only after review."""


class WorkflowStoreError(RuntimeError):
    """Base error for workflow state operations."""


class UnitAlreadyBoundError(WorkflowStoreError):
    """Raised when an active lease already holds the requested unit."""


class UnitNotReadyError(WorkflowStoreError):
    """Raised when a unit has unfinished prerequisites or non-open tasks."""


class RunNotFoundError(WorkflowStoreError):
    """Raised when a run ID does not exist or is no longer active."""


def _utc_now() -> datetime:
    return datetime.now(UTC)


def _iso(dt: datetime) -> str:
    return dt.astimezone(UTC).isoformat()


def _parse_iso(raw: str | datetime) -> datetime:
    if isinstance(raw, datetime):
        return raw.astimezone(UTC)
    return datetime.fromisoformat(raw).astimezone(UTC)


IssueIndex = dict[tuple[str, str], tuple[str, str] | None]
TaskKey = tuple[str, str, str]
AwaitingReview = dict[TaskKey, tuple[str, int | None]]
"""Delivered tasks without an accepted review: the state of the latest request and its number."""


def _index_entries(entries: Iterable[tuple[tuple[str, str], str | None, Iterable[str]]]) -> IssueIndex:
    """The plan that owns each task of an issue, or None when two plans name the same one."""
    index: IssueIndex = {}
    for owner, issue, tasks in entries:
        if issue:
            for task in tasks:
                key = (issue.lower(), task)
                index[key] = None if key in index else owner
    return index


def _index_tasks(
    plans: dict[tuple[str, str], tuple[str, PlanDocument]],
    others: Iterable[tuple[tuple[str, str], str | None, Iterable[str]]] = (),
) -> IssueIndex:
    """Index these plans with the issue and the task IDs of the plans that were not read whole."""
    own = ((owner, plan.issue, [task.id for task in plan.tasks]) for owner, (_, plan) in plans.items())
    return _index_entries([*own, *others])


def _prerequisites(
    repo: str, plan: PlanDocument, unit: PlanUnit, issue_index: IssueIndex
) -> Iterator[TaskKey | None]:
    """Each task outside the unit that it needs, or None for a reference without one owner."""
    for task in plan.tasks:
        if task.id not in unit.task_ids:
            continue
        for prereq in task.prerequisites:
            if isinstance(prereq, str):
                if prereq not in unit.task_ids:
                    yield repo, plan.feature, prereq
            else:
                target = issue_index.get((prereq.issue.lower(), prereq.task))
                yield (*target, prereq.task) if target else None


def _awaited(
    repo: str, plan: PlanDocument, units: list[PlanUnit], issue_index: IssueIndex, awaiting: AwaitingReview
) -> list[dict[str, Any]]:
    """The prerequisites of these units that wait for an accepted review."""
    needed = {key for unit in units for key in _prerequisites(repo, plan, unit, issue_index)}
    return [
        {"repo": key[0], "feature": key[1], "task_id": key[2], "state": state, "request": request}
        for key, (state, request) in sorted(awaiting.items()) if key in needed
    ]


def _without_adverse(awaiting: AwaitingReview) -> AwaitingReview:
    """An adverse review returned the work, so its correction can rest on that delivery."""
    return {key: decision for key, decision in awaiting.items() if decision[0] != register.ADVERSE}


def _not_ready(
    repo: str, feature: str, unit_id: str, plans: dict[tuple[str, str], tuple[str, PlanDocument]],
    issue_index: IssueIndex, awaiting: AwaitingReview,
) -> UnitNotReadyError:
    message = f"Unit {repo}/{feature}:{unit_id} is not ready (missing prerequisites or non-open tasks)"
    if (repo, feature) in plans:
        _, plan = plans[repo, feature]
        units = [unit for unit in plan.units if unit.id == unit_id]
        waits = []
        for row in _awaited(repo, plan, units, issue_index, awaiting):
            own = (row["repo"], row["feature"]) == (repo, feature)
            task = row["task_id"] if own else f"{row['repo']}/{row['feature']}:{row['task_id']}"
            request = f", request {row['request']}" if row["request"] else ""
            waits.append(f"{task} ({row['state']}{request})")
        if waits:
            message += "; waiting for an accepted review: " + ", ".join(waits)
        gaps = [tid for unit in units for tid in prior.unsearched(plan, unit)]
        if gaps:
            message += "; " + prior.refusal(feature, gaps)
    return UnitNotReadyError(message)


def _compute_ready_units(
    latest_plans: dict[tuple[str, str], tuple[str, PlanDocument]],
    issue_index: IssueIndex,
    task_statuses: dict[tuple[str, str, str], str],
    active_unit_leases: set[tuple[str, str, str]],
    awaiting: AwaitingReview,
    repo_filter: str | None = None,
    feature_filter: str | None = None,
) -> list[dict[str, Any]]:
    ready: list[dict[str, Any]] = []
    for (repo, feature), (git_sha, plan) in sorted(latest_plans.items()):
        if repo_filter is not None and repo != repo_filter:
            continue
        if feature_filter is not None and feature != feature_filter:
            continue
        for unit in plan.units:
            if (repo, feature, unit.id) in active_unit_leases:
                continue
            if any(task_statuses.get((repo, feature, tid), "open") != "open" for tid in unit.task_ids):
                continue
            blocked = any(
                key is None or key in awaiting or task_statuses.get(key, "open") != "completed"
                for key in _prerequisites(repo, plan, unit, issue_index)
            )
            if not blocked and not prior.unsearched(plan, unit):
                ready.append(
                    {
                        "repo": repo,
                        "feature": feature,
                        "plan_sha": git_sha,
                        "unit_id": unit.id,
                        "milestone_id": unit.milestone_id,
                        "paths": list(unit.paths),
                        "budget_hours": unit.budget_hours,
                        "agent_class": unit.agent_class,
                        "task_ids": list(unit.task_ids),
                        "formalization_search": prior.records(plan, unit.task_ids),
                    }
                )
    return ready


def _returned_text(raw: str, binding: dict[str, str]) -> PlanDocument:
    if hashlib.sha256(raw.strip().encode()).hexdigest() != binding["returned"]:
        raise UnitNotReadyError("The returned plan differs from its binding")
    return parse_plan_dict(json.loads(raw))


def _proposal(repo, feature, unit_id, binding, plans, statuses) -> None:
    """Overlay one returned unit for this lease only. Never index an uncommitted plan."""
    revision, before = plans[repo, feature]
    base = binding["base_sha"]
    path = f"specs/{before.feature}/plan.json"
    receipts = history.projection(repo, [before], base)[feature]
    raw = Path(path).read_text(encoding="utf-8")
    after = _returned_text(raw, binding)
    index = next((i for i, unit in enumerate(before.units) if not all(
        tid in receipts and statuses.get((repo, feature, tid)) == "completed" for tid in unit.task_ids
    )), len(before.units))
    rule = "Insert just one new unit before the first unfinished unit without changing existing records"
    if len(after.units) != len(before.units) + 1 or after.units[index].id != unit_id:
        raise UnitNotReadyError(rule)
    unit = after.units[index]
    if any(u.id == unit_id for u in before.units) or set(unit.task_ids).intersection(t.id for t in before.tasks):
        raise UnitNotReadyError(rule)
    if any((repo, feature, tid) in statuses for tid in unit.task_ids):
        raise UnitNotReadyError("A returned task cannot reuse an indexed task ID")
    original = json.loads(history.git("show", f"{base}:{path}"))
    rest = json.loads(raw)
    rest["units"].pop(index)
    rest["tasks"] = [t for t in rest["tasks"] if t["id"] not in unit.task_ids]
    if unit.milestone_id not in {m.id for m in before.milestones}:
        rest["milestones"] = [m for m in rest["milestones"] if m["id"] != unit.milestone_id]
    if rest != original:
        raise UnitNotReadyError(rule)
    plans[repo, feature] = revision, after


def _completion_plan(snapshot, state, sha: str) -> PlanDocument:
    """Only the bound Git content can replace the snapshot for a returned unit."""
    binding = state.get("binding", {})
    if "returned" not in binding:
        return parse_plan_dict(snapshot)
    raw = history.git("show", f"{sha}:specs/{snapshot['feature']}/plan.json")
    return _returned_text(raw, binding)


def _require_expired_binding(conn, repo, feature, unit_id, holder, binding) -> None:
    """A new lease can take over only the same holder's last expired assignment."""
    if not binding or "workflow_run_id" not in binding:
        return
    sql = """
        SELECT run_id, holder, stage, state_json FROM runs
        WHERE repo = ? AND feature = ? AND unit_id = ?
        ORDER BY created_at DESC, run_id DESC LIMIT 1
    """
    if isinstance(conn, psycopg.Connection):
        sql = sql.replace("FROM runs", "FROM workflow.runs").replace("?", "%s") + " FOR UPDATE"
    row = conn.execute(sql, (repo, feature, unit_id)).fetchone()
    if not row or row[:3] != (binding["workflow_run_id"], holder, "expired"):
        raise UnitNotReadyError("Only the latest expired lease of the same holder can be reacquired")
    state = json.loads(row[3]) if isinstance(row[3], str) else row[3]

    def terms(record):
        if not isinstance(record.get("budget"), dict):
            return record
        return {**record, "budget": {k: v for k, v in record["budget"].items() if k not in ("paused", "stopped")}}

    if terms(state.get("binding", {})) != terms(binding):
        raise UnitNotReadyError("The expired binding and the proposed assignment differ")


def _binding_record(binding: dict[str, Any] | None, unit: dict[str, Any], run_id: str) -> str:
    if binding is None:
        return "{}"
    expected = {
        "unit": unit["unit_id"], "tasks": unit["task_ids"], "paths": unit["paths"],
        "feature": "specs/" + unit["feature"],
    }
    if (not isinstance(binding, dict) or not binding.get("base_sha")
            or any(binding.get(k) != v for k, v in expected.items())):
        raise WorkflowStoreError("Native binding does not match the ready unit")
    return json.dumps({"binding": {**binding, "workflow_run_id": run_id}}, sort_keys=True)


SQLITE_SCHEMA = """
CREATE TABLE IF NOT EXISTS plan_snapshots (
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    git_sha TEXT NOT NULL,
    issue_ref TEXT,
    plan_json TEXT NOT NULL,
    loaded_at TEXT NOT NULL,
    PRIMARY KEY (repo, feature, git_sha)
);
CREATE TABLE IF NOT EXISTS task_states (
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    task_id TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open'
        CHECK (status IN ('open', 'in_progress', 'completed', 'blocked')),
    completed_sha TEXT,
    evidence_json TEXT NOT NULL DEFAULT '{}',
    updated_at TEXT NOT NULL,
    PRIMARY KEY (repo, feature, task_id)
);
CREATE TABLE IF NOT EXISTS runs (
    run_id TEXT PRIMARY KEY,
    repo TEXT NOT NULL,
    feature TEXT NOT NULL,
    unit_id TEXT NOT NULL,
    workflow TEXT NOT NULL,
    stage TEXT NOT NULL,
    plan_sha TEXT NOT NULL,
    holder TEXT NOT NULL,
    lease_expires_at TEXT NOT NULL,
    active INTEGER NOT NULL DEFAULT 1,
    state_json TEXT NOT NULL DEFAULT '{}',
    created_at TEXT NOT NULL,
    updated_at TEXT NOT NULL,
    FOREIGN KEY (repo, feature, plan_sha)
        REFERENCES plan_snapshots (repo, feature, git_sha)
);
CREATE UNIQUE INDEX IF NOT EXISTS runs_one_active_lease_per_unit
    ON runs (repo, feature, unit_id)
    WHERE active = 1;
CREATE TABLE IF NOT EXISTS verdicts (
    verdict_id TEXT PRIMARY KEY,
    run_id TEXT NOT NULL REFERENCES runs (run_id),
    subject_sha TEXT NOT NULL,
    reviewer_model TEXT NOT NULL,
    outcome TEXT NOT NULL
        CHECK (outcome IN ('accepted', 'rejected', 'needs_changes')),
    report_ref TEXT NOT NULL DEFAULT '',
    signed_by TEXT NOT NULL DEFAULT '',
    created_at TEXT NOT NULL
);
"""


class WorkflowIndex:
    """Index Git task commits and the independent clerk's signed reviews."""

    def load_plan(self, repo, git_sha, plan, initial_states=None, siblings=None):
        """Index one plan, or refuse it when it closes a cycle between milestones.

        The siblings replace the stored plans of the same repository in that check.
        """
        self.index_plans(repo, git_sha, [plan], initial_states, refuse_cycles=True, siblings=siblings)

    def index_plans(
        self, repo, git_sha, plans, initial_states=None, *, receipts=None, replaces=None, refuse_cycles=False,
        siblings=None,
    ):
        """Index plans at a revision. A recovery names the lost revision that it replaces."""
        if receipts is None:
            receipts = history.projection(repo, plans, git_sha)
        with self._connect() as conn:
            if isinstance(conn, sqlite3.Connection):
                conn.execute("BEGIN IMMEDIATE")
            for plan in sorted(plans, key=lambda p: p.feature):
                self._save_index(conn, repo, git_sha, plan, receipts[plan.feature], initial_states, replaces)
            if refuse_cycles:
                latest, _, statuses, _, _ = self._read_world(conn)
                known = {key: document for key, (_, document) in latest.items()}
                known.update(siblings or {})
                known.update({(repo, plan.feature): plan for plan in plans})
                for plan in plans:
                    if cycle := milestones.find_cycle(known, statuses, (repo, plan.feature)):
                        raise milestones.MilestoneCycleError(cycle)
            conn.commit()

    def milestone_cycles(self, plans, completed=(), siblings=None) -> list[str]:
        """Describe the milestone cycles of these plans, by (repository, feature), among the indexed plans."""
        with self._connect() as conn:
            latest, _, statuses, _, _ = self._read_world(conn)
        known = {**{key: document for key, (_, document) in latest.items()}, **(siblings or {}), **plans}
        statuses.update({node: "completed" for node in completed})
        found = (milestones.find_cycle(known, statuses, owner) for owner in plans)
        return [cycle for cycle in found if cycle]

    def _deliveries(self, conn) -> list[tuple[str, str, str, str, list[str]]]:
        """Run, repository, feature, holder and tasks of each completed reviewed run, latest last.

        A returned unit is absent from the snapshot of its lease, so its binding names the tasks.
        """
        schema = "workflow." if isinstance(conn, psycopg.Connection) else ""
        rows = conn.execute(
            f"""
            SELECT r.run_id, r.repo, r.feature, r.holder, r.unit_id, r.workflow, r.state_json, p.plan_json
            FROM {schema}runs r JOIN {schema}plan_snapshots p
              ON (p.repo, p.feature, p.git_sha) = (r.repo, r.feature, r.plan_sha)
            WHERE r.stage = 'completed' ORDER BY r.updated_at, r.created_at
            """
        ).fetchall()
        deliveries = []
        for run_id, repo, feature, holder, unit_id, workflow, state, plan in rows:
            if workflow not in REVIEWED_WORKFLOWS:
                continue
            state, plan = (json.loads(raw) if isinstance(raw, str) else raw for raw in (state, plan))
            tasks = state["binding"]["tasks"] if "binding" in state else next(
                unit["task_ids"] for unit in plan["units"] if unit["id"] == unit_id
            )
            deliveries.append((run_id, repo, feature, holder, tasks))
        return deliveries

    def sync_register(self, entries: list[dict[str, Any]]) -> int:
        """Index the decision of each contribution request for every run that it covers."""
        requests = sorted(register.decisions(entries), key=lambda item: item["request"])
        now = _iso(_utc_now())
        indexed = 0
        with self._connect() as conn:
            postgres = isinstance(conn, psycopg.Connection)
            if not postgres:
                conn.execute("BEGIN IMMEDIATE")
            schema, mark = ("workflow.", "%s") if postgres else ("", "?")
            completed = {
                (repo, feature, task): sha for repo, feature, task, sha in conn.execute(
                    f"SELECT repo, feature, task_id, completed_sha FROM {schema}task_states WHERE status = 'completed'"
                ).fetchall()
            }
            deliveries = self._deliveries(conn)
            for item in requests:
                for run_id, repo, feature, holder, tasks in deliveries:
                    if (repo.lower() != item["repository"].lower()
                            or holder.removeprefix("speckit-flow:") not in item["runs"]
                            or not any(completed.get((repo, feature, task)) in item["commits"]
                                       or item["unit"] == f"specs/{feature}:{task}" for task in tasks)):
                        continue
                    conn.execute(
                        f"""
                        INSERT INTO {schema}verdicts (
                            verdict_id, run_id, subject_sha, reviewer_model, outcome, report_ref, signed_by, created_at
                        )
                        VALUES ({", ".join([mark] * 8)})
                        ON CONFLICT (verdict_id) DO UPDATE SET
                            subject_sha = excluded.subject_sha, reviewer_model = excluded.reviewer_model,
                            outcome = excluded.outcome
                        """,
                        (f"register-{item['request']}-{run_id}", run_id, item["revision"] or "",
                         f"register:{item['state']}",
                         "accepted" if item["state"] == register.ACCEPTED else "needs_changes",
                         f"clerk:request:{item['request']}", "clerk", now),
                    )
                    indexed += 1
            conn.commit()
        return indexed

    def _awaiting_review(self, conn, task_statuses: dict[TaskKey, str], holder: str | None) -> AwaitingReview:
        """Completed tasks whose delivering run belongs to another holder and has no accepted decision."""
        if self.register_directory is None:
            return {}
        schema = "workflow." if isinstance(conn, psycopg.Connection) else ""
        decided: dict[str, tuple[str, int]] = {}
        for verdict_id, run_id, model in conn.execute(
            f"SELECT verdict_id, run_id, reviewer_model FROM {schema}verdicts WHERE verdict_id LIKE 'register-%'"
        ).fetchall():
            request = int(verdict_id.split("-")[1])
            if run_id not in decided or request > decided[run_id][1]:
                decided[run_id] = model.removeprefix("register:"), request
        delivered = {
            (repo, feature, task): (run_id, owner)
            for run_id, repo, feature, owner, tasks in self._deliveries(conn) for task in tasks
        }
        awaiting: AwaitingReview = {}
        for key, (run_id, owner) in delivered.items():
            decision = decided.get(run_id, (register.NO_REQUEST, None))
            if task_statuses.get(key) == "completed" and owner != holder and decision[0] != register.ACCEPTED:
                awaiting[key] = decision
        return awaiting

    def reviewed_runs(self, repo: str, native_run: str, commits: set[str]) -> list[str]:
        if not commits:
            return []
        holder = f"speckit-flow:{native_run}"
        with self._connect() as conn:
            sql = """
                SELECT r.run_id, r.unit_id, p.plan_json, s.task_id, s.completed_sha
                FROM runs r JOIN plan_snapshots p
                  ON (p.repo, p.feature, p.git_sha) = (r.repo, r.feature, r.plan_sha)
                JOIN task_states s ON (s.repo, s.feature) = (r.repo, r.feature)
                WHERE r.repo = ? AND r.holder = ? AND r.stage = 'completed'
                  AND s.completed_sha IS NOT NULL
            """
            if isinstance(conn, psycopg.Connection):
                conn.execute("SET LOCAL search_path = pg_catalog, workflow")
                sql = sql.replace("?", "%s")
            rows = conn.execute(sql, (repo, holder))
            matched = set()
            for run, unit, raw, task, sha in rows:
                if sha not in commits or run in matched:
                    continue
                plan = json.loads(raw) if isinstance(raw, str) else raw
                if any(u["id"] == unit and task in u["task_ids"] for u in plan["units"]):
                    matched.add(run)
            return sorted(matched)


class SqliteWorkflowStore(WorkflowIndex):
    """Single-host SQLite implementation. SPECKIT_REGISTER names its register and activates the review gate."""

    @property
    def register_directory(self) -> Path | None:
        directory = os.environ.get("SPECKIT_REGISTER")
        return Path(directory) if directory else None

    def __init__(self, path: Path) -> None:
        self.path = path
        self.path.parent.mkdir(parents=True, exist_ok=True)
        with self._connect() as conn:
            conn.executescript(SQLITE_SCHEMA)
            conn.commit()

    def _connect(self) -> sqlite3.Connection:
        conn = sqlite3.connect(self.path, isolation_level=None)
        conn.execute("PRAGMA foreign_keys = ON")
        return conn

    def _expire_stale_leases(self, conn: sqlite3.Connection, now_iso: str) -> None:
        stale = conn.execute(
            "SELECT run_id, repo, feature, unit_id, plan_sha FROM runs WHERE active = 1 AND lease_expires_at <= ?",
            (now_iso,),
        ).fetchall()
        for run_id, repo, feature, unit_id, plan_sha in stale:
            conn.execute(
                "UPDATE runs SET active = 0, stage = 'expired', updated_at = ? WHERE run_id = ?",
                (now_iso, run_id),
            )
            snap = conn.execute(
                "SELECT plan_json FROM plan_snapshots WHERE repo = ? AND feature = ? AND git_sha = ?",
                (repo, feature, plan_sha),
            ).fetchone()
            if snap is not None:
                plan = parse_plan_dict(json.loads(snap[0]))
                for unit in plan.units:
                    if unit.id == unit_id:
                        for tid in unit.task_ids:
                            conn.execute(
                                "UPDATE task_states SET status = 'open', updated_at = ? "
                                "WHERE repo = ? AND feature = ? AND task_id = ? AND status = 'in_progress'",
                                (now_iso, repo, feature, tid),
                            )

    def _read_world(
        self, conn: sqlite3.Connection, holder: str | None = None, repo: str | None = None
    ) -> tuple[
        dict[tuple[str, str], tuple[str, PlanDocument]],
        IssueIndex,
        dict[tuple[str, str, str], str],
        set[tuple[str, str, str]],
        AwaitingReview,
    ]:
        rows = conn.execute(
            "SELECT repo, feature, git_sha, plan_json FROM plan_snapshots ORDER BY loaded_at ASC, rowid ASC"
        ).fetchall()
        latest = {(owner, feature): (git_sha, json.loads(plan_json)) for owner, feature, git_sha, plan_json in rows}
        latest_plans: dict[tuple[str, str], tuple[str, PlanDocument]] = {
            key: (git_sha, parse_plan_dict(raw))
            for key, (git_sha, raw) in latest.items() if repo is None or key[0] == repo
        }
        issue_index = _index_tasks(latest_plans, (
            (key, raw.get("issue"), [task["id"] for task in raw["tasks"]])
            for key, (_, raw) in latest.items() if key not in latest_plans
        ))

        task_statuses: dict[tuple[str, str, str], str] = {
            (r, f, t): s
            for r, f, t, s in conn.execute(
                "SELECT repo, feature, task_id, status FROM task_states"
            ).fetchall()
        }
        active_leases: set[tuple[str, str, str]] = {
            (r, f, u)
            for r, f, u in conn.execute(
                "SELECT repo, feature, unit_id FROM runs WHERE active = 1"
            ).fetchall()
        }
        awaiting = self._awaiting_review(conn, task_statuses, holder)
        return latest_plans, issue_index, task_statuses, active_leases, awaiting

    def _save_index(
        self,
        conn,
        repo: str,
        git_sha: str,
        plan: PlanDocument,
        receipts: dict[str, dict[str, Any]],
        initial_states: dict[str, dict[str, Any]] | None = None,
        replaces: str | None = None,
    ) -> None:
        now_iso = _iso(_utc_now())
        latest = conn.execute(
            "SELECT git_sha FROM plan_snapshots WHERE repo = ? AND feature = ? ORDER BY loaded_at DESC LIMIT 1",
            (repo, plan.feature),
        ).fetchone()
        if latest and latest[0] != replaces:
            history.require_ancestor(latest[0], git_sha)
        payload = json.dumps(plan.to_dict(), sort_keys=True)
        conn.execute(
            """
            INSERT INTO plan_snapshots (repo, feature, git_sha, issue_ref, plan_json, loaded_at)
            VALUES (?, ?, ?, ?, ?, ?)
            ON CONFLICT (repo, feature, git_sha)
            DO UPDATE SET issue_ref = excluded.issue_ref, plan_json = excluded.plan_json, loaded_at = excluded.loaded_at
            """,
            (repo, plan.feature, git_sha, plan.issue, payload, now_iso),
        )
        for task in plan.tasks:
            init = receipts.get(task.id, {})
            status = "completed" if init else "open"
            completed_sha = init.get("completed_sha")
            supplied = (initial_states or {}).get(task.id, {})
            evidence_json = json.dumps(supplied.get("evidence") or init.get("evidence", {}), sort_keys=True)
            conn.execute(
                """
                INSERT INTO task_states (repo, feature, task_id, status, completed_sha, evidence_json, updated_at)
                VALUES (?, ?, ?, ?, ?, ?, ?)
                ON CONFLICT (repo, feature, task_id) DO UPDATE SET
                    status = excluded.status, completed_sha = excluded.completed_sha,
                    updated_at = excluded.updated_at,
                    evidence_json = CASE WHEN task_states.evidence_json = '{}'
                        THEN excluded.evidence_json ELSE task_states.evidence_json END
                WHERE task_states.status <> 'in_progress' OR excluded.status = 'completed'
                """,
                (repo, plan.feature, task.id, status, completed_sha, evidence_json, now_iso),
            )

    def ready_units(
        self, repo: str | None = None, feature: str | None = None, holder: str | None = None
    ) -> list[dict[str, Any]]:
        now_iso = _iso(_utc_now())
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            self._expire_stale_leases(conn, now_iso)
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, holder, repo)
            conn.execute("COMMIT")
        return _compute_ready_units(
            latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
        )

    def bind_unit(
        self,
        repo: str,
        feature: str,
        unit_id: str,
        holder: str,
        ttl_seconds: int = 3600,
        binding: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        now = _utc_now()
        now_iso = _iso(now)
        expires_iso = _iso(now + timedelta(seconds=ttl_seconds))
        run_id = uuid.uuid4().hex[:12]

        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            self._expire_stale_leases(conn, now_iso)
            existing = conn.execute(
                "SELECT run_id, holder FROM runs WHERE repo = ? AND feature = ? AND unit_id = ? AND active = 1",
                (repo, feature, unit_id),
            ).fetchone()
            if existing is not None:
                conn.execute("ROLLBACK")
                raise UnitAlreadyBoundError(
                    f"Unit {repo}/{feature}:{unit_id} is already held by {existing[1]} (run {existing[0]})"
                )
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, holder)
            _require_expired_binding(conn, repo, feature, unit_id, holder, binding)
            if binding and "returned" in binding:
                _proposal(repo, feature, unit_id, binding, latest_plans, task_statuses)
                issue_index = _index_tasks(latest_plans)
                awaiting = _without_adverse(awaiting)
            ready = _compute_ready_units(
                latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
            )
            matching = [u for u in ready if u["unit_id"] == unit_id]
            if not matching:
                conn.execute("ROLLBACK")
                raise _not_ready(repo, feature, unit_id, latest_plans, issue_index, awaiting)
            unit_info = matching[0]
            record = _binding_record(binding, unit_info, run_id)
            git_sha, plan = latest_plans[(repo, feature)]
            conn.execute(
                """
                INSERT INTO runs (
                    run_id, repo, feature, unit_id, workflow, stage, plan_sha,
                    holder, lease_expires_at, active, state_json, created_at, updated_at
                )
                VALUES (?, ?, ?, ?, ?, 'execute', ?, ?, ?, 1, ?, ?, ?)
                """,
                (run_id, repo, feature, unit_id, plan.workflow, git_sha, holder, expires_iso, record, now_iso, now_iso),
            )
            for tid in unit_info["task_ids"]:
                conn.execute(
                    "UPDATE task_states SET status = 'in_progress', updated_at = ? WHERE repo = ? AND feature = ? AND task_id = ?",
                    (now_iso, repo, feature, tid),
                )
            conn.execute("COMMIT")

        return {
            "run_id": run_id,
            "repo": repo,
            "feature": feature,
            "unit_id": unit_id,
            "plan_sha": git_sha,
            "holder": holder,
            "lease_expires_at": expires_iso,
            "task_ids": unit_info["task_ids"],
            "paths": unit_info["paths"],
        }

    def complete_run(
        self,
        run_id: str,
        completed_sha: str,
        evidence: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        now_iso = _iso(_utc_now())
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            row = conn.execute(
                "SELECT repo, feature, unit_id, plan_sha, active, state_json FROM runs WHERE run_id = ? AND lease_expires_at > ?",
                (run_id, now_iso),
            ).fetchone()
            if row is None or row[4] != 1:
                conn.execute("ROLLBACK")
                raise RunNotFoundError(f"Active run not found: {run_id}")
            repo, feature, unit_id, plan_sha, _, state = row
            snap = conn.execute(
                "SELECT plan_json FROM plan_snapshots WHERE repo = ? AND feature = ? AND git_sha = ?",
                (repo, feature, plan_sha),
            ).fetchone()
            assert snap is not None
            plan = _completion_plan(json.loads(snap[0]), json.loads(state), completed_sha)
            unit = next(u for u in plan.units if u.id == unit_id)
            head, receipts = history.verify_unit(repo, plan, unit, completed_sha)
            details = {tid: {"evidence": evidence} for tid in unit.task_ids}
            self._save_index(conn, repo, head, plan, receipts, details)
            conn.execute(
                "UPDATE runs SET active = 0, stage = 'completed', updated_at = ? WHERE run_id = ?",
                (now_iso, run_id),
            )
            conn.execute("COMMIT")
        return {
            "run_id": run_id,
            "repo": repo,
            "feature": feature,
            "unit_id": unit_id,
            "completed_sha": completed_sha,
            "task_ids": list(unit.task_ids),
        }

    def release_run(self, run_id: str) -> dict[str, Any]:
        now_iso = _iso(_utc_now())
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            row = conn.execute(
                "SELECT repo, feature, unit_id, plan_sha, active, state_json FROM runs WHERE run_id = ?",
                (run_id,),
            ).fetchone()
            if row is None or row[4] != 1:
                conn.execute("ROLLBACK")
                raise RunNotFoundError(f"Active run not found: {run_id}")
            repo, feature, unit_id, plan_sha, _, state = row
            snap = conn.execute(
                "SELECT plan_json FROM plan_snapshots WHERE repo = ? AND feature = ? AND git_sha = ?",
                (repo, feature, plan_sha),
            ).fetchone()
            assert snap is not None
            plan = parse_plan_dict(json.loads(snap[0]))
            task_ids = () if 'returned' in json.loads(state).get('binding', {}) else next(
                u.task_ids for u in plan.units if u.id == unit_id
            )
            for tid in task_ids:
                conn.execute(
                    "UPDATE task_states SET status = 'open', updated_at = ? "
                    "WHERE repo = ? AND feature = ? AND task_id = ? AND status = 'in_progress'",
                    (now_iso, repo, feature, tid),
                )
            conn.execute(
                "UPDATE runs SET active = 0, stage = 'released', updated_at = ? WHERE run_id = ?",
                (now_iso, run_id),
            )
            conn.execute("COMMIT")
        return {"run_id": run_id, "released": True}

    def record_verdict(
        self,
        run_id: str,
        subject_sha: str,
        reviewer_model: str,
        outcome: str,
        report_ref: str = "",
        signed_by: str = "",
    ) -> dict[str, Any]:
        if outcome not in VALID_OUTCOMES:
            raise WorkflowStoreError(f"Invalid verdict outcome: {outcome!r}")
        verdict_id = uuid.uuid4().hex[:12]
        now_iso = _iso(_utc_now())
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            exists = conn.execute("SELECT 1 FROM runs WHERE run_id = ?", (run_id,)).fetchone()
            if exists is None:
                conn.execute("ROLLBACK")
                raise RunNotFoundError(f"Run not found: {run_id}")
            conn.execute(
                """
                INSERT INTO verdicts (
                    verdict_id, run_id, subject_sha, reviewer_model, outcome, report_ref, signed_by, created_at
                )
                VALUES (?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (verdict_id, run_id, subject_sha, reviewer_model, outcome, report_ref, signed_by, now_iso),
            )
            conn.execute("COMMIT")
        return {
            "verdict_id": verdict_id,
            "run_id": run_id,
            "subject_sha": subject_sha,
            "reviewer_model": reviewer_model,
            "outcome": outcome,
        }

    def task_states_for(self, repo: str, feature: str) -> dict[str, dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                WITH latest AS (
                    SELECT repo, feature, plan_json FROM plan_snapshots
                    WHERE repo = ? AND feature = ? ORDER BY loaded_at DESC, rowid DESC LIMIT 1
                )
                SELECT s.task_id, s.status, s.completed_sha, s.evidence_json
                FROM latest JOIN task_states s USING (repo, feature)
                JOIN json_each(latest.plan_json, '$.tasks') t ON json_extract(t.value, '$.id') = s.task_id
                """,
                (repo, feature),
            ).fetchall()
        return {
            tid: {
                "status": status,
                "completed_sha": sha,
                "evidence": json.loads(ev),
            }
            for tid, status, sha, ev in rows
        }

    def status(
        self, repo: str | None = None, feature: str | None = None
    ) -> list[dict[str, Any]]:
        now_iso = _iso(_utc_now())
        with self._connect() as conn:
            conn.execute("BEGIN IMMEDIATE")
            self._expire_stale_leases(conn, now_iso)
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, repo=repo)
            active_runs_rows = conn.execute(
                "SELECT run_id, repo, feature, unit_id, holder, stage, lease_expires_at, created_at, state_json FROM runs WHERE active = 1"
            ).fetchall()
            verdict_rows = conn.execute(
                """
                SELECT v.verdict_id, r.repo, r.feature, v.run_id, v.subject_sha,
                       v.reviewer_model, v.outcome, v.report_ref, v.signed_by, v.created_at
                FROM verdicts v
                JOIN runs r ON r.run_id = v.run_id
                ORDER BY v.created_at DESC
                """
            ).fetchall()
            conn.execute("COMMIT")

        ready = _compute_ready_units(
            latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
        )
        ready_by_key: dict[tuple[str, str], list[str]] = {}
        for item in ready:
            ready_by_key.setdefault((item["repo"], item["feature"]), []).append(item["unit_id"])

        runs_by_key: dict[tuple[str, str], list[dict[str, Any]]] = {}
        for run_id, r_repo, r_feat, unit_id, holder, stage, exp, started, state in active_runs_rows:
            runs_by_key.setdefault((r_repo, r_feat), []).append(
                {
                    "run_id": run_id,
                    "unit_id": unit_id,
                    "holder": holder,
                    "stage": stage,
                    "binding": (json.loads(state) if isinstance(state, str) else state).get("binding"),
                    "started_at": _iso(_parse_iso(started)),
                    "lease_expires_at": exp,
                }
            )

        verdicts_by_key: dict[tuple[str, str], list[dict[str, Any]]] = {}
        for vid, v_repo, v_feat, rid, sha, model, outcome, ref, signed, created in verdict_rows:
            verdicts_by_key.setdefault((v_repo, v_feat), []).append(
                {
                    "verdict_id": vid,
                    "run_id": rid,
                    "subject_sha": sha,
                    "reviewer_model": model,
                    "outcome": outcome,
                    "report_ref": ref,
                    "signed_by": signed,
                    "created_at": created,
                }
            )

        out: list[dict[str, Any]] = []
        for (r_repo, r_feat), (git_sha, plan) in sorted(latest_plans.items()):
            if repo is not None and r_repo != repo:
                continue
            if feature is not None and r_feat != feature:
                continue
            counts = {"open": 0, "in_progress": 0, "completed": 0, "blocked": 0}
            unfinished = [
                unit for unit in plan.units
                if any(task_statuses.get((r_repo, r_feat, tid)) != "completed" for tid in unit.task_ids)
            ]
            for t in plan.tasks:
                st = task_statuses.get((r_repo, r_feat, t.id), "open")
                counts[st] = counts.get(st, 0) + 1
            out.append(
                {
                    "repo": r_repo,
                    "feature": r_feat,
                    "title": plan.title,
                    "issue": plan.issue,
                    "plan_sha": git_sha,
                    "total": len(plan.tasks),
                    "milestones": {
                        milestone.id: {
                            "total": len(ids),
                            "completed": sum(
                                task_statuses.get((r_repo, r_feat, tid)) == "completed" for tid in ids
                            ),
                        }
                        for milestone in plan.milestones
                        for ids in [[
                            tid for unit in plan.units if unit.milestone_id == milestone.id
                            for tid in unit.task_ids
                        ]]
                    },
                    **counts,
                    "ready_units": ready_by_key.get((r_repo, r_feat), []),
                    "awaiting_review": _awaited(r_repo, plan, unfinished, issue_index, awaiting),
                    "active_runs": runs_by_key.get((r_repo, r_feat), []),
                    "latest_verdicts": verdicts_by_key.get((r_repo, r_feat), [])[:5],
                }
            )
        return out


class PostgresWorkflowStore(WorkflowIndex):
    """PostgreSQL 18 workflow.* schema backend (rack shared cluster).

    The register directory is a constant, so a worker cannot point the gate at entries that it wrote.
    """

    register_directory = Path("/var/lib/clerk/entries")

    def __init__(self, conninfo: str) -> None:
        self.conninfo = conninfo

    def _connect(self) -> psycopg.Connection[Any]:
        return psycopg.connect(self.conninfo, autocommit=False)

    def _expire_stale_leases(self, conn: psycopg.Connection[Any]) -> None:
        stale = conn.execute(
            """
            SELECT run_id, repo, feature, unit_id, plan_sha
            FROM workflow.runs
            WHERE active AND lease_expires_at <= now()
            FOR UPDATE
            """
        ).fetchall()
        for run_id, repo, feature, unit_id, plan_sha in stale:
            conn.execute(
                "UPDATE workflow.runs SET active = false, stage = 'expired', updated_at = now() WHERE run_id = %s",
                (run_id,),
            )
            snap = conn.execute(
                "SELECT plan_json FROM workflow.plan_snapshots WHERE repo = %s AND feature = %s AND git_sha = %s",
                (repo, feature, plan_sha),
            ).fetchone()
            if snap is not None:
                plan = parse_plan_dict(snap[0])
                for unit in plan.units:
                    if unit.id == unit_id:
                        for tid in unit.task_ids:
                            conn.execute(
                                """
                                UPDATE workflow.task_states
                                SET status = 'open', updated_at = now()
                                WHERE repo = %s AND feature = %s AND task_id = %s AND status = 'in_progress'
                                """,
                                (repo, feature, tid),
                            )

    def _read_world(
        self, conn: psycopg.Connection[Any], holder: str | None = None, repo: str | None = None
    ) -> tuple[
        dict[tuple[str, str], tuple[str, PlanDocument]],
        IssueIndex,
        dict[tuple[str, str, str], str],
        set[tuple[str, str, str]],
        AwaitingReview,
    ]:
        latest = """
            SELECT DISTINCT ON (repo, feature) repo, feature, git_sha, plan_json
            FROM workflow.plan_snapshots
            ORDER BY repo, feature, loaded_at DESC
        """
        rows = conn.execute(
            f"SELECT repo, feature, git_sha, plan_json FROM ({latest}) latest"
            " WHERE %(repo)s::text IS NULL OR repo = %(repo)s",
            {"repo": repo},
        ).fetchall()
        latest_plans: dict[tuple[str, str], tuple[str, PlanDocument]] = {
            (owner, feature): (git_sha, parse_plan_dict(plan_json)) for owner, feature, git_sha, plan_json in rows
        }
        others = [] if repo is None else conn.execute(
            f"""
            SELECT repo, feature, plan_json->>'issue',
                   ARRAY(SELECT task->>'id' FROM jsonb_array_elements(plan_json->'tasks') task)
            FROM ({latest}) latest
            WHERE repo <> %(repo)s
            """,
            {"repo": repo},
        ).fetchall()
        issue_index = _index_tasks(
            latest_plans, (((owner, feature), issue, tasks) for owner, feature, issue, tasks in others)
        )

        task_statuses: dict[tuple[str, str, str], str] = {
            (r, f, t): s
            for r, f, t, s in conn.execute(
                "SELECT repo, feature, task_id, status FROM workflow.task_states"
            ).fetchall()
        }
        active_leases: set[tuple[str, str, str]] = {
            (r, f, u)
            for r, f, u in conn.execute(
                "SELECT repo, feature, unit_id FROM workflow.runs WHERE active"
            ).fetchall()
        }
        awaiting = self._awaiting_review(conn, task_statuses, holder)
        return latest_plans, issue_index, task_statuses, active_leases, awaiting

    def _save_index(
        self,
        conn,
        repo: str,
        git_sha: str,
        plan: PlanDocument,
        receipts: dict[str, dict[str, Any]],
        initial_states: dict[str, dict[str, Any]] | None = None,
        replaces: str | None = None,
    ) -> None:
        conn.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (repo + "/" + plan.feature,))
        latest = conn.execute(
            "SELECT git_sha FROM workflow.plan_snapshots WHERE repo = %s AND feature = %s ORDER BY loaded_at DESC LIMIT 1",
            (repo, plan.feature),
        ).fetchone()
        if latest and latest[0] != replaces:
            history.require_ancestor(latest[0], git_sha)
        payload = json.dumps(plan.to_dict(), sort_keys=True)
        conn.execute(
            """
            INSERT INTO workflow.plan_snapshots (repo, feature, git_sha, issue_ref, plan_json, loaded_at)
            VALUES (%s, %s, %s, %s, %s::jsonb, clock_timestamp())
            ON CONFLICT (repo, feature, git_sha)
            DO UPDATE SET issue_ref = EXCLUDED.issue_ref,
                          plan_json = EXCLUDED.plan_json,
                          loaded_at = clock_timestamp()
            """,
            (repo, plan.feature, git_sha, plan.issue, payload),
        )
        for task in plan.tasks:
            init = receipts.get(task.id, {})
            status = "completed" if init else "open"
            completed_sha = init.get("completed_sha")
            supplied = (initial_states or {}).get(task.id, {})
            evidence_json = json.dumps(supplied.get("evidence") or init.get("evidence", {}), sort_keys=True)
            conn.execute(
                """
                INSERT INTO workflow.task_states (repo, feature, task_id, status, completed_sha, evidence_json, updated_at)
                VALUES (%s, %s, %s, %s, %s, %s::jsonb, now())
                ON CONFLICT (repo, feature, task_id) DO UPDATE SET
                    status = excluded.status, completed_sha = excluded.completed_sha,
                    updated_at = excluded.updated_at,
                    evidence_json = CASE WHEN task_states.evidence_json = '{}'
                        THEN excluded.evidence_json ELSE task_states.evidence_json END
                WHERE task_states.status <> 'in_progress' OR excluded.status = 'completed'
                """,
                (repo, plan.feature, task.id, status, completed_sha, evidence_json),
            )

    def ready_units(
        self, repo: str | None = None, feature: str | None = None, holder: str | None = None
    ) -> list[dict[str, Any]]:
        with self._connect() as conn:
            self._expire_stale_leases(conn)
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, holder, repo)
            conn.commit()
        return _compute_ready_units(
            latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
        )

    def bind_unit(
        self,
        repo: str,
        feature: str,
        unit_id: str,
        holder: str,
        ttl_seconds: int = 3600,
        binding: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        run_id = uuid.uuid4().hex[:12]
        expires = _utc_now() + timedelta(seconds=ttl_seconds)

        with self._connect() as conn:
            self._expire_stale_leases(conn)
            existing = conn.execute(
                """
                SELECT run_id, holder FROM workflow.runs
                WHERE repo = %s AND feature = %s AND unit_id = %s AND active
                FOR UPDATE
                """,
                (repo, feature, unit_id),
            ).fetchone()
            if existing is not None:
                conn.rollback()
                raise UnitAlreadyBoundError(
                    f"Unit {repo}/{feature}:{unit_id} is already held by {existing[1]} (run {existing[0]})"
                )
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, holder)
            _require_expired_binding(conn, repo, feature, unit_id, holder, binding)
            if binding and "returned" in binding:
                _proposal(repo, feature, unit_id, binding, latest_plans, task_statuses)
                issue_index = _index_tasks(latest_plans)
                awaiting = _without_adverse(awaiting)
            ready = _compute_ready_units(
                latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
            )
            matching = [u for u in ready if u["unit_id"] == unit_id]
            if not matching:
                conn.rollback()
                raise _not_ready(repo, feature, unit_id, latest_plans, issue_index, awaiting)
            unit_info = matching[0]
            record = _binding_record(binding, unit_info, run_id)
            git_sha, plan = latest_plans[(repo, feature)]
            conn.execute("SELECT set_config('speckit.lease_revision', %s, true)", (str(LEASE_REVISION),))
            conn.execute(
                """
                INSERT INTO workflow.runs (
                    run_id, repo, feature, unit_id, workflow, stage, plan_sha,
                    holder, lease_expires_at, active, state_json
                )
                VALUES (%s, %s, %s, %s, %s, 'execute', %s, %s, %s, true, %s::jsonb)
                """,
                (run_id, repo, feature, unit_id, plan.workflow, git_sha, holder, expires, record),
            )
            for tid in unit_info["task_ids"]:
                conn.execute(
                    """
                    UPDATE workflow.task_states
                    SET status = 'in_progress', updated_at = now()
                    WHERE repo = %s AND feature = %s AND task_id = %s
                    """,
                    (repo, feature, tid),
                )
            conn.commit()

        return {
            "run_id": run_id,
            "repo": repo,
            "feature": feature,
            "unit_id": unit_id,
            "plan_sha": git_sha,
            "holder": holder,
            "lease_expires_at": _iso(expires),
            "task_ids": unit_info["task_ids"],
            "paths": unit_info["paths"],
        }

    def complete_run(
        self,
        run_id: str,
        completed_sha: str,
        evidence: dict[str, Any] | None = None,
    ) -> dict[str, Any]:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT repo, feature, unit_id, plan_sha, active, state_json FROM workflow.runs WHERE run_id = %s AND lease_expires_at > now() FOR UPDATE",
                (run_id,),
            ).fetchone()
            if row is None or not row[4]:
                conn.rollback()
                raise RunNotFoundError(f"Active run not found: {run_id}")
            repo, feature, unit_id, plan_sha, _, state = row
            snap = conn.execute(
                "SELECT plan_json FROM workflow.plan_snapshots WHERE repo = %s AND feature = %s AND git_sha = %s",
                (repo, feature, plan_sha),
            ).fetchone()
            assert snap is not None
            plan = _completion_plan(snap[0], state, completed_sha)
            unit = next(u for u in plan.units if u.id == unit_id)
            head, receipts = history.verify_unit(repo, plan, unit, completed_sha)
            details = {tid: {"evidence": evidence} for tid in unit.task_ids}
            self._save_index(conn, repo, head, plan, receipts, details)
            conn.execute(
                "UPDATE workflow.runs SET active = false, stage = 'completed', updated_at = now() WHERE run_id = %s",
                (run_id,),
            )
            conn.commit()
        return {
            "run_id": run_id,
            "repo": repo,
            "feature": feature,
            "unit_id": unit_id,
            "completed_sha": completed_sha,
            "task_ids": list(unit.task_ids),
        }

    def release_run(self, run_id: str) -> dict[str, Any]:
        with self._connect() as conn:
            row = conn.execute(
                "SELECT repo, feature, unit_id, plan_sha, active, state_json FROM workflow.runs WHERE run_id = %s FOR UPDATE",
                (run_id,),
            ).fetchone()
            if row is None or not row[4]:
                conn.rollback()
                raise RunNotFoundError(f"Active run not found: {run_id}")
            repo, feature, unit_id, plan_sha, _, state = row
            snap = conn.execute(
                "SELECT plan_json FROM workflow.plan_snapshots WHERE repo = %s AND feature = %s AND git_sha = %s",
                (repo, feature, plan_sha),
            ).fetchone()
            assert snap is not None
            plan = parse_plan_dict(snap[0])
            task_ids = () if 'returned' in state.get('binding', {}) else next(
                u.task_ids for u in plan.units if u.id == unit_id
            )
            for tid in task_ids:
                conn.execute(
                    """
                    UPDATE workflow.task_states
                    SET status = 'open', updated_at = now()
                    WHERE repo = %s AND feature = %s AND task_id = %s AND status = 'in_progress'
                    """,
                    (repo, feature, tid),
                )
            conn.execute(
                "UPDATE workflow.runs SET active = false, stage = 'released', updated_at = now() WHERE run_id = %s",
                (run_id,),
            )
            conn.commit()
        return {"run_id": run_id, "released": True}

    def record_verdict(
        self,
        run_id: str,
        subject_sha: str,
        reviewer_model: str,
        outcome: str,
        report_ref: str = "",
        signed_by: str = "",
    ) -> dict[str, Any]:
        if outcome not in VALID_OUTCOMES:
            raise WorkflowStoreError(f"Invalid verdict outcome: {outcome!r}")
        verdict_id = uuid.uuid4().hex[:12]
        with self._connect() as conn:
            exists = conn.execute(
                "SELECT 1 FROM workflow.runs WHERE run_id = %s", (run_id,)
            ).fetchone()
            if exists is None:
                conn.rollback()
                raise RunNotFoundError(f"Run not found: {run_id}")
            conn.execute(
                """
                INSERT INTO workflow.verdicts (
                    verdict_id, run_id, subject_sha, reviewer_model, outcome, report_ref, signed_by
                )
                VALUES (%s, %s, %s, %s, %s, %s, %s)
                """,
                (verdict_id, run_id, subject_sha, reviewer_model, outcome, report_ref, signed_by),
            )
            conn.commit()
        return {
            "verdict_id": verdict_id,
            "run_id": run_id,
            "subject_sha": subject_sha,
            "reviewer_model": reviewer_model,
            "outcome": outcome,
        }

    def task_states_for(self, repo: str, feature: str) -> dict[str, dict[str, Any]]:
        with self._connect() as conn:
            rows = conn.execute(
                """
                WITH latest AS (
                    SELECT repo, feature, plan_json FROM workflow.plan_snapshots
                    WHERE repo = %s AND feature = %s ORDER BY loaded_at DESC LIMIT 1
                )
                SELECT s.task_id, s.status, s.completed_sha, s.evidence_json
                FROM latest CROSS JOIN LATERAL jsonb_array_elements(latest.plan_json->'tasks') t
                JOIN workflow.task_states s ON s.repo = latest.repo AND s.feature = latest.feature
                    AND s.task_id = t.value->>'id'
                """,
                (repo, feature),
            ).fetchall()
        return {
            tid: {"status": status, "completed_sha": sha, "evidence": ev}
            for tid, status, sha, ev in rows
        }

    def status(
        self, repo: str | None = None, feature: str | None = None
    ) -> list[dict[str, Any]]:
        with self._connect() as conn:
            self._expire_stale_leases(conn)
            latest_plans, issue_index, task_statuses, active_leases, awaiting = self._read_world(conn, repo=repo)
            active_runs_rows = conn.execute(
                "SELECT run_id, repo, feature, unit_id, holder, stage, lease_expires_at, created_at, state_json FROM workflow.runs WHERE active"
            ).fetchall()
            verdict_rows = conn.execute(
                """
                SELECT v.verdict_id, r.repo, r.feature, v.run_id, v.subject_sha,
                       v.reviewer_model, v.outcome, v.report_ref, v.signed_by, v.created_at
                FROM workflow.verdicts v
                JOIN workflow.runs r ON r.run_id = v.run_id
                ORDER BY v.created_at DESC
                """
            ).fetchall()
            conn.commit()

        ready = _compute_ready_units(
            latest_plans, issue_index, task_statuses, active_leases, awaiting, repo, feature
        )
        ready_by_key: dict[tuple[str, str], list[str]] = {}
        for item in ready:
            ready_by_key.setdefault((item["repo"], item["feature"]), []).append(item["unit_id"])

        runs_by_key: dict[tuple[str, str], list[dict[str, Any]]] = {}
        for run_id, r_repo, r_feat, unit_id, holder, stage, exp, started, state in active_runs_rows:
            runs_by_key.setdefault((r_repo, r_feat), []).append(
                {
                    "run_id": run_id,
                    "unit_id": unit_id,
                    "holder": holder,
                    "stage": stage,
                    "binding": (json.loads(state) if isinstance(state, str) else state).get("binding"),
                    "started_at": _iso(_parse_iso(started)),
                    "lease_expires_at": _iso(_parse_iso(exp)),
                }
            )

        verdicts_by_key: dict[tuple[str, str], list[dict[str, Any]]] = {}
        for vid, v_repo, v_feat, rid, sha, model, outcome, ref, signed, created in verdict_rows:
            verdicts_by_key.setdefault((v_repo, v_feat), []).append(
                {
                    "verdict_id": vid,
                    "run_id": rid,
                    "subject_sha": sha,
                    "reviewer_model": model,
                    "outcome": outcome,
                    "report_ref": ref,
                    "signed_by": signed,
                    "created_at": _iso(_parse_iso(created)),
                }
            )

        out: list[dict[str, Any]] = []
        for (r_repo, r_feat), (git_sha, plan) in sorted(latest_plans.items()):
            if repo is not None and r_repo != repo:
                continue
            if feature is not None and r_feat != feature:
                continue
            counts = {"open": 0, "in_progress": 0, "completed": 0, "blocked": 0}
            unfinished = [
                unit for unit in plan.units
                if any(task_statuses.get((r_repo, r_feat, tid)) != "completed" for tid in unit.task_ids)
            ]
            for t in plan.tasks:
                st = task_statuses.get((r_repo, r_feat, t.id), "open")
                counts[st] = counts.get(st, 0) + 1
            out.append(
                {
                    "repo": r_repo,
                    "feature": r_feat,
                    "title": plan.title,
                    "issue": plan.issue,
                    "plan_sha": git_sha,
                    "total": len(plan.tasks),
                    "milestones": {
                        milestone.id: {
                            "total": len(ids),
                            "completed": sum(
                                task_statuses.get((r_repo, r_feat, tid)) == "completed" for tid in ids
                            ),
                        }
                        for milestone in plan.milestones
                        for ids in [[
                            tid for unit in plan.units if unit.milestone_id == milestone.id
                            for tid in unit.task_ids
                        ]]
                    },
                    **counts,
                    "ready_units": ready_by_key.get((r_repo, r_feat), []),
                    "awaiting_review": _awaited(r_repo, plan, unfinished, issue_index, awaiting),
                    "active_runs": runs_by_key.get((r_repo, r_feat), []),
                    "latest_verdicts": verdicts_by_key.get((r_repo, r_feat), [])[:5],
                }
            )
        return out
