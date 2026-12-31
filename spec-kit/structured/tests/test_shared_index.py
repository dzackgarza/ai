"""A lost indexed revision, and plans that wait for each other through milestones."""

import json
import shlex
import subprocess
from pathlib import Path

import pytest

from speckit_structured.cli import main
from speckit_structured.convert import convert_itree_tasks_md

REPO = "test/structured"
TRAILERS = "Spec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: specs/001-first"


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True).strip()


def configure() -> None:
    for key, value in {"user.name": "Fixture", "user.email": "fixture@example.invalid",
                       "core.hooksPath": "/dev/null", "commit.gpgsign": "false"}.items():
        git("config", key, value)


@pytest.fixture
def hosts(tmp_path, monkeypatch):
    """Two clones of one origin. Git reaches origin through its GitHub address and a local transport."""
    bare = tmp_path / "origin.git"
    git("init", "-q", "--bare", "-b", "main", str(bare))
    transport = tmp_path / "ssh"
    transport.write_text(f'#!/bin/sh\nfor last; do :; done\nexec "${{last%% *}}" {shlex.quote(str(bare))}\n')
    transport.chmod(0o755)
    monkeypatch.setenv("GIT_SSH_COMMAND", str(transport))
    monkeypatch.setenv("GIT_SSH_VARIANT", "simple")
    monkeypatch.setenv("SPECKIT_DB", f"sqlite:///{tmp_path / 'store.db'}")
    worker, other = tmp_path / "worker", tmp_path / "other"
    worker.mkdir()
    monkeypatch.chdir(worker)
    git("init", "-q", "-b", "main")
    configure()
    git("remote", "add", "origin", f"git@github.com:{REPO}.git")
    for name in ("001-first", "002-second"):
        plan, _ = convert_itree_tasks_md("# Example\n- [ ] T001 Write\n- [ ] T002 Check\n", feature=name)
        path = Path("specs", name, "plan.json")
        path.parent.mkdir(parents=True)
        path.write_text(json.dumps(plan))
    git("add", "specs")
    git("commit", "-qm", "Define work")
    git("push", "-q", "origin", "main")
    git("clone", "-q", f"git@github.com:{REPO}.git", str(other))
    return worker, other, monkeypatch.chdir


def finish(task: str) -> str:
    git("commit", "--allow-empty", "-qm", f"Finish\n\nSpec-Kit-Tasks: {task}\n{TRAILERS}")
    return git("rev-parse", "HEAD")


def load(feature: str = "001-first") -> int:
    return main(["load", f"specs/{feature}/plan.json", "--repo", REPO, "--sha", git("rev-parse", "HEAD")])


def status(capsys):
    capsys.readouterr()
    assert main(["status", "--repo", REPO]) == 0
    shown = capsys.readouterr()
    return {row["feature"]: (row["plan_sha"], row["completed"]) for row in json.loads(shown.out)}, shown.err


def test_status_replaces_a_revision_that_origin_does_not_hold(hosts, capsys):
    worker, other, chdir = hosts
    base = git("rev-parse", "HEAD")
    lost = finish("T001")
    load()
    load("002-second")
    assert status(capsys)[0]["001-first"] == (lost, 1)
    chdir(other)
    rows, said = status(capsys)
    assert rows == {"001-first": (base, 0), "002-second": (base, 0)}
    assert lost in said and f"origin/main {base}" in said and "1 completed tasks" in said
    assert lost not in status(capsys)[1]
    chdir(worker)
    assert status(capsys)[0]["001-first"] == (lost, 1)


def test_a_refresh_with_nothing_to_recover_reads_the_index_once(hosts, capsys, monkeypatch):
    from speckit_structured.store import SqliteWorkflowStore

    assert load() == 0
    assert load("002-second") == 0
    expected, _ = status(capsys)
    reads = []
    read = SqliteWorkflowStore.status

    def counted(self, **filters):
        reads.append(filters)
        return read(self, **filters)

    monkeypatch.setattr(SqliteWorkflowStore, "status", counted)
    assert status(capsys)[0] == expected
    assert reads == [{"repo": REPO, "feature": None}] * 2


def test_load_replaces_a_revision_that_origin_does_not_hold(hosts, capsys):
    worker, other, chdir = hosts
    lost = finish("T001")
    load()
    chdir(other)
    assert load() == 0
    assert lost in capsys.readouterr().err


def test_a_pushed_task_branch_keeps_its_index(hosts, capsys):
    worker, other, chdir = hosts
    held = finish("T001")
    load()
    git("push", "-q", "origin", "HEAD:refs/heads/held-units/one")
    chdir(other)
    rows, said = status(capsys)
    assert rows["001-first"] == (held, 1)
    assert "origin/held-units/one contains it" in said
    for refused in (load, lambda: main(["bind", REPO, "001-first", "U02", "--holder", "x"])):
        with pytest.raises(SystemExit, match=f"{held}.*origin/held-units/one"):
            refused()
    git("merge", "-q", "--ff-only", "origin/held-units/one")
    assert load() == 0


def test_a_deleted_branch_no_longer_holds_its_revision(hosts, capsys):
    worker, other, chdir = hosts
    base = git("rev-parse", "HEAD")
    finish("T001")
    load()
    git("push", "-q", "origin", "HEAD:refs/heads/held-units/one")
    chdir(other)
    git("fetch", "-q", "origin")
    git("push", "-q", "origin", ":refs/heads/held-units/one")
    assert status(capsys)[0]["001-first"] == (base, 0)


def test_an_active_lease_protects_an_unpushed_revision(hosts, capsys):
    worker, other, chdir = hosts
    held = finish("T001")
    load()
    assert main(["bind", REPO, "001-first", "U02", "--holder", "worker-1"]) == 0
    chdir(other)
    rows, said = status(capsys)
    assert rows["001-first"] == (held, 1)
    assert "worker-1 has an active lease" in said


def test_an_unreachable_origin_replaces_nothing(hosts, capsys, monkeypatch):
    worker, other, chdir = hosts
    lost = finish("T001")
    load()
    chdir(other)
    monkeypatch.setenv("GIT_SSH_COMMAND", "/bin/false")
    with pytest.raises(SystemExit, match="Could not ask origin"):
        main(["status", "--repo", REPO])
    chdir(worker)
    assert status(capsys)[0]["001-first"] == (lost, 1)


def write(feature: str, issue: str, milestones: dict[str, dict[str, list]]) -> None:
    """Write a plan from {milestone: {task: prerequisites}}, with one task in each unit."""
    path = Path("specs", feature, "plan.json")
    plan = json.loads(path.read_text())
    stage, unit, task = plan["milestones"][0], plan["units"][0], plan["tasks"][0]
    tasks = {tid: (mid, needs) for mid, row in milestones.items() for tid, needs in row.items()}
    plan.update(
        issue=issue,
        milestones=[dict(stage, id=mid) for mid in milestones],
        units=[dict(unit, id="U" + tid[1:], milestone_id=mid, task_ids=[tid]) for tid, (mid, _) in tasks.items()],
        tasks=[dict(task, id=tid, prerequisites=needs) for tid, (_, needs) in tasks.items()],
    )
    path.write_text(json.dumps(plan))
    git("commit", "-qam", f"Plan {feature}")


def cross(number: int, task: str) -> dict[str, str]:
    return {"issue": f"{REPO}#{number}", "task": task}


def test_a_cycle_between_milestones_is_refused(hosts, capsys):
    write("001-first", f"{REPO}#1", {"v1": {"T001": [cross(2, "T001")], "T002": ["T001"]}})
    write("002-second", f"{REPO}#2", {"v1": {"T001": [], "T002": [cross(1, "T002")]}})
    load()
    path = "specs/002-second/plan.json"
    words = r"Milestone cycle: .*002-second:T001 \(milestone v1 also holds T002\) -> .*002-second:T002"
    with pytest.raises(SystemExit, match=words):
        load("002-second")
    with pytest.raises(SystemExit, match=words):
        main(["validate", path])
    assert set(status(capsys)[0]) == {"001-first"}
    write("002-second", f"{REPO}#2", {"v1": {"T001": []}, "v2": {"T002": [cross(1, "T002")]}})
    assert main(["validate", path]) == 0
    assert json.loads(capsys.readouterr().out)["milestone_cycles"] == "none"
    assert load("002-second") == 0


def test_a_completed_prerequisite_waits_for_no_milestone(hosts):
    write("001-first", f"{REPO}#1", {"v1": {"T001": [], "T002": [cross(2, "T001")]}})
    write("002-second", f"{REPO}#2", {"v1": {"T001": [cross(1, "T001")], "T002": []}})
    load()
    with pytest.raises(SystemExit, match="Milestone cycle: "):
        load("002-second")
    finish("T001")
    assert load() == 0
    assert load("002-second") == 0


def test_status_reports_a_committed_cycle_and_still_answers(hosts, capsys):
    load()
    load("002-second")
    write("001-first", f"{REPO}#1", {"v1": {"T001": [cross(2, "T001")], "T002": ["T001"]}})
    write("002-second", f"{REPO}#2", {"v1": {"T001": [], "T002": [cross(1, "T002")]}})
    rows, said = status(capsys)
    assert len(rows) == 2 and "Milestone cycle: " in said


def test_one_change_can_divide_the_milestones_of_another_feature(hosts, capsys):
    write("001-first", f"{REPO}#1", {"v1": {"T001": [cross(2, "T001")], "T002": ["T001"]}})
    write("002-second", f"{REPO}#2", {"v1": {"T001": [], "T002": [cross(1, "T002")]}})
    git("tag", "cyclic")
    git("reset", "-q", "--hard", "HEAD~2")
    load()
    load("002-second")
    git("merge", "-q", "--ff-only", "cyclic")
    assert "Milestone cycle: " in status(capsys)[1]
    write("002-second", f"{REPO}#2", {"v1": {"T001": []}, "v2": {"T002": [cross(1, "T002")]}})
    assert main(["validate", "specs/001-first/plan.json"]) == 0
    assert load() == 0
    assert load("002-second") == 0
    assert status(capsys)[1] == ""
