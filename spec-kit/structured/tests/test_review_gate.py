"""A delivered prerequisite is met once the clerk's register accepts its contribution."""

import hashlib
import json
import sqlite3
import subprocess
import sys

import pytest

from speckit_structured import register
from speckit_structured.plan import parse_plan_dict
from speckit_structured.store import PostgresWorkflowStore, SqliteWorkflowStore, UnitNotReadyError

REPO = "Example/Project"
PROVIDER, CONSUMER = "001-provider", "002-consumer"
RUN = "6fe98d13"
OWNER, OTHER = f"speckit-flow:{RUN}", "speckit-flow:c0c5749a"


def _plan(feature, issue, prerequisites):
    """One task per unit; prerequisites maps each task ID to what it needs."""
    return parse_plan_dict({
        "schema_version": "speckit.plan.v1", "feature": feature, "title": feature, "issue": issue,
        "workflow": "owner-sdd",
        "requirements": [{"id": "FR-001", "statement": "Works.", "acceptance": "true"}],
        "milestones": [{"id": "v1", "title": "First", "deliverable": "Result", "inspect": "true",
                        "acceptance_cmd": "true", "budget_hours": 2}],
        "units": [{"id": "U" + task[2:], "milestone_id": "v1", "paths": ["src"], "budget_hours": 1,
                   "agent_class": "standard", "task_ids": [task]} for task in prerequisites],
        "tasks": [{"id": task, "description": task, "prerequisites": needs, "requirements": ["FR-001"],
                   "acceptance": "true", "expected_evidence": "output"} for task, needs in prerequisites.items()],
    })


PLANS = [
    _plan(PROVIDER, "example/project#1", {"T001": [], "T002": ["T001"], "T003": ["T002"]}),
    _plan(CONSUMER, "example/project#2", {"T001": [{"issue": "example/project#1", "task": "T001"}]}),
]


class Project:
    def __init__(self, root):
        self.root = root
        self.git("init", "-q")
        for key, value in {"user.name": "Test", "user.email": "test@example.invalid",
                           "core.hooksPath": "/dev/null", "commit.gpgsign": "false"}.items():
            self.git("config", key, value)
        self.git("remote", "add", "origin", f"git@github.com:{REPO}.git")
        for plan in PLANS:
            path = root / "specs" / plan.feature / "plan.json"
            path.parent.mkdir(parents=True)
            path.write_text(json.dumps(plan.to_dict()), encoding="utf-8")
        self.git("add", "specs")
        self.git("commit", "-qm", "Plan")
        self.store = SqliteWorkflowStore(root / "workflow.db")

    def git(self, *args):
        return subprocess.check_output(["git", *args], cwd=self.root, text=True).strip()

    def commit_task(self, task):
        self.git("commit", "--allow-empty", "-qm", f"Implement\n\nSpec-Kit-Step: git-commit-execute\n"
                 f"Spec-Kit-Tasks: {task}\nSpec-Kit-Feature: specs/{PROVIDER}")
        return self.git("rev-parse", "HEAD")

    def index(self):
        self.store.index_plans(REPO, self.git("rev-parse", "HEAD"), PLANS)

    def deliver(self, unit="U01", holder=OWNER):
        """Bind and complete one provider unit; return its commit."""
        self.sync()
        run = self.store.bind_unit(REPO, PROVIDER, unit, holder=holder)
        commit = self.commit_task("T0" + unit[1:])
        self.store.complete_run(run["run_id"], commit)
        return commit

    def sync(self):
        if self.store.register_directory:
            self.store.sync_register(register.load(self.store.register_directory))

    def ready(self, holder=None):
        self.sync()
        return [(unit["feature"], unit["unit_id"]) for unit in self.store.ready_units(holder=holder)]

    def register_rows(self):
        with sqlite3.connect(self.store.path) as conn:
            return conn.execute("SELECT * FROM verdicts ORDER BY verdict_id").fetchall()


SUCCESSORS = [(PROVIDER, "U02"), (CONSUMER, "U01")]


@pytest.fixture
def project(tmp_path, monkeypatch):
    root = tmp_path / "project"
    root.mkdir()
    monkeypatch.chdir(root)
    monkeypatch.delenv("SPECKIT_REGISTER", raising=False)
    project = Project(root)
    project.index()
    return project


@pytest.fixture
def file_entry(tmp_path, monkeypatch):
    entries = tmp_path / "entries"
    entries.mkdir()
    monkeypatch.setenv("SPECKIT_REGISTER", str(entries))

    def add(**entry):
        number = len(list(entries.iterdir())) + 1
        (entries / f"{number:06}.json").write_text(json.dumps({"number": number, **entry}), encoding="utf-8")
        return number

    return add


def _review(file_entry, request, *outcomes):
    """None stands for a review that did not finish."""
    for outcome in outcomes:
        result = {"outcome": outcome} if outcome else {"unfinished": "quota exhausted"}
        file_entry(form="review", request=request, **result)


def _request(file_entry, delivered, *outcomes, **subject):
    asked = {"phase": "contribution", "repository": REPO.lower(), "unit": "example/project#1", "runs": [RUN],
             "revision": "f" * 40, "commits": None, **subject}
    number = file_entry(form="request", subject=asked, facts={"commits": delivered})
    _review(file_entry, number, *outcomes)
    return number


def _assert_waits(project, state, request):
    assert project.ready() == []
    reason = state if request is None else f"{state}, request {request}"
    with pytest.raises(UnitNotReadyError) as same_feature:
        project.store.bind_unit(REPO, PROVIDER, "U02", holder=OTHER)
    assert f"accepted review: T001 ({reason})" in str(same_feature.value)
    with pytest.raises(UnitNotReadyError) as other_feature:
        project.store.bind_unit(REPO, CONSUMER, "U01", holder=OTHER)
    assert f"accepted review: {REPO}/{PROVIDER}:T001 ({reason})" in str(other_feature.value)
    waiting = [{"repo": REPO, "feature": PROVIDER, "task_id": "T001", "state": state, "request": request}]
    assert [row["awaiting_review"] for row in project.store.status()] == [waiting, waiting]


def test_delivered_task_without_request_holds_its_successors(project, file_entry):
    project.deliver()
    _assert_waits(project, "no request", None)


@pytest.mark.parametrize(("outcomes", "state"), [
    ([], "pending"),
    (["aligned"], "pending"),
    (["aligned", None], "pending"),
    (["aligned", "adverse"], "adverse"),
    (["aligned", "aligned", "adverse"], "adverse"),
])
def test_undecided_or_adverse_request_holds_the_successors(project, file_entry, outcomes, state):
    commit = project.deliver()
    _assert_waits(project, state, _request(file_entry, [commit], *outcomes))


def test_a_request_without_facts_covers_no_commit(project, file_entry):
    project.deliver()
    asked = {"phase": "contribution", "repository": REPO.lower(), "unit": "example/project#1", "runs": [RUN],
             "revision": None, "commits": None}
    _review(file_entry, file_entry(form="request", subject=asked, facts=None), "aligned", "aligned")
    _assert_waits(project, "no request", None)


def test_two_aligned_reviews_admit_the_successors(project, file_entry):
    _request(file_entry, [project.deliver()], "aligned", None, "aligned")
    assert project.ready() == SUCCESSORS
    assert [row["awaiting_review"] for row in project.store.status()] == [[], []]
    project.store.bind_unit(REPO, PROVIDER, "U02", holder=OTHER)


@pytest.mark.parametrize("place", ["facts", "subject", "unit"])
def test_a_request_covers_a_run_by_commit_or_by_task(project, file_entry, place):
    commit = project.deliver()
    named = {"facts": {}, "subject": {"commits": [commit]}, "unit": {"unit": f"specs/{PROVIDER}:T001"}}[place]
    _request(file_entry, [commit] if place == "facts" else [], "aligned", "aligned", **named)
    assert project.ready() == SUCCESSORS


@pytest.mark.parametrize("holder", [RUN, OWNER])
def test_the_holder_matches_the_request_with_and_without_its_prefix(project, file_entry, holder):
    _request(file_entry, [project.deliver(holder=holder)], "aligned", "aligned")
    assert project.ready() == SUCCESSORS


def test_the_latest_request_decides(project, file_entry):
    """The tenth entry and later ones follow the ninth by number, not by text."""
    commit = project.deliver()
    _request(file_entry, [commit], "aligned", "aligned")
    assert project.ready() == SUCCESSORS
    pending = _request(file_entry, [commit])
    _assert_waits(project, "pending", pending)
    _review(file_entry, pending, "aligned", "adverse")
    _assert_waits(project, "adverse", pending)
    for _ in range(3):
        latest = _request(file_entry, [commit], "aligned", "aligned")
    assert latest > 10
    assert project.ready() == SUCCESSORS


def test_the_holder_binds_its_own_correction_after_an_adverse_review(project, file_entry):
    _request(file_entry, [project.deliver()], "aligned", "adverse")
    assert project.ready() == []
    assert project.ready(holder=OTHER) == []
    assert project.ready(holder=OWNER) == SUCCESSORS
    with pytest.raises(UnitNotReadyError):
        project.store.bind_unit(REPO, PROVIDER, "U02", holder=OTHER)
    project.store.bind_unit(REPO, PROVIDER, "U02", holder=OWNER)


def _returned(project):
    """Propose a correction that rests on T001 in the checkout; return its binding."""
    path = project.root / "specs" / PROVIDER / "plan.json"
    plan = json.loads(path.read_text(encoding="utf-8"))
    correction = _plan(PROVIDER, "example/project#1", {"T001": [], "T004": ["T001"]}).to_dict()
    plan["units"].insert(1, correction["units"][1])
    plan["tasks"].append(correction["tasks"][1])
    raw = json.dumps(plan)
    path.write_text(raw, encoding="utf-8")
    return {"unit": "U04", "tasks": ["T004"], "paths": ["src"], "feature": f"specs/{PROVIDER}",
            "base_sha": project.git("rev-parse", "HEAD"), "returned": hashlib.sha256(raw.encode()).hexdigest()}


def test_another_holder_binds_the_unit_that_an_adverse_review_returned(project, file_entry):
    request = _request(file_entry, [project.deliver()], "aligned", "adverse")
    _assert_waits(project, "adverse", request)
    lease = project.store.bind_unit(REPO, PROVIDER, "U04", holder=OTHER, binding=_returned(project))
    assert lease["task_ids"] == ["T004"]
    _assert_waits(project, "adverse", request)


@pytest.mark.parametrize("state", ["no request", "pending"])
def test_a_returned_unit_waits_without_an_adverse_review(project, file_entry, state):
    commit = project.deliver()
    if state == "pending":
        _request(file_entry, [commit], "aligned")
    project.sync()
    with pytest.raises(UnitNotReadyError, match=rf"accepted review: T001 \({state}"):
        project.store.bind_unit(REPO, PROVIDER, "U04", holder=OTHER, binding=_returned(project))


def test_a_later_request_covers_every_commit_of_its_run(project, file_entry):
    first = project.deliver()
    _request(file_entry, [first], "aligned", "adverse", unit=f"specs/{PROVIDER}:T001")
    correction = project.deliver("U02")
    assert project.ready() == []
    _request(file_entry, [first, correction], "aligned", "aligned", unit=f"specs/{PROVIDER}:T001")
    assert project.ready() == [(PROVIDER, "U03"), (CONSUMER, "U01")]


def test_sync_is_idempotent_and_follows_the_reviews(project, file_entry):
    request = _request(file_entry, [project.deliver()], "aligned")
    project.sync()
    [pending] = project.register_rows()
    assert pending[0] == f"register-{request}-{pending[1]}"
    assert pending[2:7] == ("f" * 40, "register:pending", "needs_changes", f"clerk:request:{request}", "clerk")
    project.sync()
    assert project.register_rows() == [pending]
    _review(file_entry, request, "aligned")
    project.sync()
    [accepted] = project.register_rows()
    assert accepted[:3] == pending[:3]
    assert accepted[3:5] == ("register:accepted", "accepted")
    assert project.ready() == SUCCESSORS


@pytest.mark.parametrize("other", [
    {"repository": "example/other"}, {"runs": ["c0c5749a"]}, {"phase": "plan"}, {"foreign_commit": True},
])
def test_a_request_that_does_not_cover_the_run_writes_no_row(project, file_entry, other):
    commit = project.deliver()
    if other.pop("foreign_commit", False):
        commit = "e" * 40
    _request(file_entry, [commit], "aligned", "aligned", **other)
    _assert_waits(project, "no request", None)
    assert project.register_rows() == []


def test_a_row_of_the_verdict_command_does_not_decide(project, file_entry):
    project.deliver()
    [(run_id, *_)] = project.store._deliveries(project.store._connect())
    project.store.record_verdict(run_id, "f" * 40, "reviewer", "accepted", signed_by="clerk")
    _assert_waits(project, "no request", None)


def test_absent_register_accepts_no_task(project, monkeypatch, tmp_path):
    project.deliver()
    monkeypatch.setenv("SPECKIT_REGISTER", str(tmp_path / "absent"))
    _assert_waits(project, "no request", None)


def test_task_completed_without_a_run_satisfies_its_successors(project, file_entry):
    project.commit_task("T001")
    project.index()
    assert project.ready() == SUCCESSORS


def test_sqlite_without_a_register_admits_on_completion(project):
    project.deliver()
    assert project.ready() == SUCCESSORS


def test_the_shared_store_reads_only_the_clerks_register(file_entry):
    assert str(PostgresWorkflowStore("").register_directory) == "/var/lib/clerk/entries"


def test_commands_index_the_register_before_they_read(project, file_entry):
    def speckit(*args):
        proc = subprocess.run(
            [sys.executable, "-m", "speckit_structured.cli", "--db", f"sqlite:///{project.store.path}", *args],
            capture_output=True, text=True, check=False,
        )
        return json.loads(proc.stdout) if proc.returncode == 0 else proc.stderr

    commit = project.deliver()
    request = _request(file_entry, [commit], "aligned", "adverse")
    assert speckit("ready", "--repo", REPO) == []
    assert [unit["unit_id"] for unit in speckit("ready", "--repo", REPO, "--holder", OWNER)] == ["U02", "U01"]
    assert f"T001 (adverse, request {request})" in speckit("bind", REPO, PROVIDER, "U02", "--holder", OTHER)
    request = _request(file_entry, [commit], "aligned")
    assert speckit("status", "--repo", REPO)[0]["awaiting_review"][0]["request"] == request
    _review(file_entry, request, "aligned")
    assert speckit("register-sync")["indexed"] == 2
    assert project.store.status()[0]["awaiting_review"] == []
    assert speckit("bind", REPO, PROVIDER, "U02", "--holder", OTHER)["unit_id"] == "U02"
