"""A delivered prerequisite is met once the clerk's register accepts its contribution."""

import json
import subprocess

import pytest

from speckit_structured.plan import parse_plan_dict
from speckit_structured.store import SqliteWorkflowStore, UnitNotReadyError

REPO = "Example/Project"
PROVIDER, CONSUMER = "001-provider", "002-consumer"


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
    _plan(PROVIDER, "example/project#1", {"T001": [], "T002": ["T001"]}),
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

    def deliver(self):
        self.index()
        run = self.store.bind_unit(REPO, PROVIDER, "U01", holder="worker")
        self.store.complete_run(run["run_id"], self.commit_task("T001"))

    def ready(self):
        return [(unit["feature"], unit["unit_id"]) for unit in self.store.ready_units()]


SUCCESSORS = [(PROVIDER, "U02"), (CONSUMER, "U01")]


@pytest.fixture
def project(tmp_path, monkeypatch):
    root = tmp_path / "project"
    root.mkdir()
    monkeypatch.chdir(root)
    monkeypatch.delenv("SPECKIT_REGISTER", raising=False)
    return Project(root)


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


def _request(file_entry, *outcomes, phase="contribution", unit=f"specs/{PROVIDER}:T001"):
    """File a request with its reviews; None stands for a review that did not finish."""
    number = file_entry(form="request", subject={"phase": phase, "repository": REPO.lower(), "unit": unit})
    for outcome in outcomes:
        result = {"outcome": outcome} if outcome else {"unfinished": "quota exhausted"}
        file_entry(form="review", request=number, **result)
    return number


def _assert_waits(project, state, request):
    assert project.ready() == []
    reason = state if request is None else f"{state}, request {request}"
    with pytest.raises(UnitNotReadyError) as same_feature:
        project.store.bind_unit(REPO, PROVIDER, "U02", holder="worker")
    assert f"accepted review: T001 ({reason})" in str(same_feature.value)
    with pytest.raises(UnitNotReadyError) as other_feature:
        project.store.bind_unit(REPO, CONSUMER, "U01", holder="worker")
    assert f"accepted review: {REPO}/{PROVIDER}:T001 ({reason})" in str(other_feature.value)
    waiting = [{"repo": REPO, "feature": PROVIDER, "task_id": "T001", "state": state, "request": request}]
    assert [row["awaiting_review"] for row in project.store.status()] == [waiting, waiting]


def test_delivered_task_without_request_holds_its_successors(project, file_entry):
    project.deliver()
    _assert_waits(project, "no request", None)


@pytest.mark.parametrize(("outcomes", "state"), [
    ([], "review pending"),
    (["aligned"], "review pending"),
    (["aligned", None], "review pending"),
    (["aligned", "adverse"], "adverse"),
    (["aligned", "aligned", "adverse"], "adverse"),
])
def test_undecided_or_adverse_request_holds_the_successors(project, file_entry, outcomes, state):
    project.deliver()
    _assert_waits(project, state, _request(file_entry, *outcomes))


def test_two_aligned_reviews_admit_the_successors(project, file_entry):
    project.deliver()
    _request(file_entry, "aligned", None, "aligned")
    assert project.ready() == SUCCESSORS
    assert [row["awaiting_review"] for row in project.store.status()] == [[], []]
    project.store.bind_unit(REPO, PROVIDER, "U02", holder="worker")


def test_the_latest_request_decides(project, file_entry):
    project.deliver()
    _request(file_entry, "aligned", "aligned")
    assert project.ready() == SUCCESSORS
    _assert_waits(project, "adverse", _request(file_entry, "aligned", "adverse"))
    _request(file_entry, "aligned", "aligned")
    assert project.ready() == SUCCESSORS


@pytest.mark.parametrize("other", [
    {"phase": "plan"},
    {"unit": f"specs/{PROVIDER}:T001,T002"},
    {"unit": f"specs/{CONSUMER}:T001"},
])
def test_requests_for_other_subjects_do_not_decide_the_task(project, file_entry, other):
    project.deliver()
    _request(file_entry, "aligned", "aligned", **other)
    _assert_waits(project, "no request", None)


def test_unreadable_register_accepts_no_task(project, monkeypatch, tmp_path):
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
