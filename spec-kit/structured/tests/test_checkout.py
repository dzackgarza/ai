"""Recovery uses only Git and the current checkout."""

import json
import subprocess
from pathlib import Path

import pytest

from speckit_structured.checkout import next_work
from speckit_structured.convert import convert_itree_tasks_md


def git(*args: str) -> str:
    return subprocess.check_output(["git", *args], text=True).strip()


@pytest.fixture
def checkout(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    git("init", "-q")
    git("config", "user.name", "Fixture")
    git("config", "user.email", "fixture@example.invalid")
    git("config", "core.hooksPath", "/dev/null")
    git("config", "commit.gpgsign", "false")
    for name in ("001-first", "002-second"):
        p = Path("specs") / name
        p.mkdir(parents=True)
        plan, _ = convert_itree_tasks_md("# Example\n- [ ] T001 Write\n- [ ] T002 Check\n", feature=name)
        plan["units"][0]["paths"] = [name + ".py"]
        plan["tasks"][1]["prerequisites"] = ["T001"]
        (p / "plan.json").write_text(json.dumps(plan))
    git("add", "specs")
    git("commit", "-qm", "Define work")


def test_fresh_checkout_and_uncommitted_work(checkout):
    path = Path("001-first.py")
    path.write_text("pass\n")
    git("add", str(path))
    path.write_text("value = 1\n")
    work = next_work()
    assert work["changes"] == ["AM 001-first.py"]
    assert work["features"][0]["inspect"][0]["edits"] == [str(path)]
    assert work["features"][0]["inspect"][0]["contract"][0]["description"] == "Write"
    assert work["features"][0]["blocked"] == {"U02": ["T001"]}
    assert not Path(".specify").exists()


def test_generated_view_is_not_work_or_evidence(checkout):
    path = Path("specs/001-first/tasks.md")
    path.write_text("- [x] T001 Write\n")
    result = next_work("specs/001-first")
    assert result["unmatched_paths"] == [str(path)]
    assert result["features"][0]["task_commits"] == {}
    assert result["features"][0]["inspect"][0]["edits"] == []


def test_render_uncommitted_plan_uses_only_matching_git_receipts(checkout):
    from speckit_structured.checkout import completion_states
    from speckit_structured.plan import load_plan

    git("commit", "--allow-empty", "-qm", "Done\n\nSpec-Kit-Tasks: T001\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: specs/001-first")
    path = Path("specs/001-first/plan.json")
    plan = json.loads(path.read_text())
    plan["milestones"][0]["title"] = "Read the result"
    path.write_text(json.dumps(plan))
    states = completion_states(Path.cwd(), load_plan(path))
    assert set(states) == {"T001"}
    assert states["T001"]["status"] == "completed"
    assert completion_states(Path.cwd(), load_plan(Path("specs/002-second/plan.json"))) == {}
    plan["tasks"][0]["acceptance"] = "Changed requirement"
    path.write_text(json.dumps(plan))
    assert completion_states(Path.cwd(), load_plan(path)) == {}


def test_migration_preserves_historical_git_evidence(tmp_path, monkeypatch):
    monkeypatch.chdir(tmp_path)
    git("init", "-q")
    git("config", "user.name", "Fixture")
    git("config", "user.email", "fixture@example.invalid")
    git("config", "core.hooksPath", "/dev/null")
    git("config", "commit.gpgsign", "false")
    feature = Path("specs/001-first")
    feature.mkdir(parents=True)
    original = "# Work\n- [x] T001 Write\n- [ ] T002 Test\n"
    (feature / "tasks.md").write_text(original)
    git("add", "specs")
    git("commit", "-qm", "Existing work\n\nSpec-Kit-Tasks: T001\nSpec-Kit-Step: git-commit-execute")
    before = git("rev-parse", "HEAD")
    plan, _ = convert_itree_tasks_md(original, feature=feature.name)
    (feature / "plan.json").write_text(json.dumps(plan))
    (feature / "tasks.md").write_text("<!-- GENERATED -->\n- [x] T002 Test\n")
    git("add", "specs")
    git("commit", "-qm", "Convert")
    assert next_work()["features"][0]["task_commits"] == {"T001": before}
    plan["tasks"][0]["token_budget"] = 1200
    (feature / "plan.json").write_text(json.dumps(plan))
    git("commit", "-qam", "Change resource allowance")
    assert next_work()["features"][0]["task_commits"] == {"T001": before}
    from speckit_structured.checkout import completion_states
    from speckit_structured.plan import load_plan

    assert set(completion_states(Path.cwd(), load_plan(feature / "plan.json"))) == {"T001"}
    plan["tasks"][0]["acceptance"] = "New check"
    (feature / "plan.json").write_text(json.dumps(plan))
    git("commit", "-qam", "Change migrated requirement")
    assert next_work()["features"][0]["task_commits"] == {}


def test_combined_graph_reads_the_receipt_from_its_owning_checkout(checkout, tmp_path, tmp_path_factory):
    from speckit_structured.plan import parse_plan_dict
    from speckit_structured.render import render_tasks_markdown

    path = Path("specs/003-proof/tasks.md")
    path.parent.mkdir()
    source = """# Proof [#3](https://github.com/owner/project/issues/3)
<!-- itree-task-document:v1:start -->
## Milestone v1.1: Prove the result
Deliverable: A theorem
Inspect: Read the proof
Acceptance: just test
### Unit U01: T001
Paths: Proof.lean
Budget: 1h
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = []
    evidence = {"resolved": [{"kind": "commit", "sha": "abc"}]}
    goals = []
    description = "Prove the theorem"
    acceptance = "The proof compiles"
<!-- itree-task-document:v1:end -->
"""
    path.write_text(source)
    git("add", str(path))
    git("commit", "-qm", "Prove the result")
    plan, states = convert_itree_tasks_md(source, feature=path.parent.name)
    view = render_tasks_markdown(parse_plan_dict(plan), states)
    assert '"resolved"' in view
    group = tmp_path_factory.mktemp("graph")
    (group / "project").symlink_to(tmp_path, target_is_directory=True)
    name = f"project/{path}"
    entry = {"source": view, "completed": ["T001"], "plan": json.dumps(plan)}
    request = group / "request.json"
    request.write_text(json.dumps({"sources": {name: entry}}))
    workflows = Path(__file__).resolve().parents[2] / "workflows"
    result = subprocess.run(
        ["uv", "run", "--locked", "--project", workflows, "python", workflows / "itree_records.py", request],
        cwd=group, text=True, capture_output=True,
    )
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["documents"][name]["tasks"][0]["state"] == "complete"


def test_feature_scoping_and_revert(checkout):
    trailers = "Spec-Kit-Tasks: T001\nSpec-Kit-Step: git-commit-execute"
    git("commit", "--allow-empty", "-qm", "Ambiguous\n\n" + trailers)
    unknown = git("rev-parse", "HEAD")
    git("commit", "--allow-empty", "-qm", "Done\n\n" + trailers + "\nSpec-Kit-Feature: specs/001-first")
    landed = git("rev-parse", "HEAD")
    work = next_work()
    assert work["unassigned_commits"] == [unknown]
    assert work["features"][0]["task_commits"] == {"T001": landed}
    assert work["features"][0]["ready"] == ["U02"]
    assert work["features"][1]["ready"] == ["U01"]
    git("commit", "--allow-empty", "-qm", "Revert\n\nThis reverts commit " + landed + ".")
    assert next_work("specs/001-first")["features"][0]["ready"] == ["U01"]


def test_changed_requirement_reopens_task(checkout):
    git("commit", "--allow-empty", "-qm", "Done\n\nSpec-Kit-Tasks: T001\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: specs/001-first")
    path = Path("specs/001-first/plan.json")
    plan = json.loads(path.read_text())
    plan["tasks"][0]["acceptance"] = "Different proof"
    path.write_text(json.dumps(plan))
    with pytest.raises(ValueError, match="plan diff"):
        next_work()
    git("commit", "-qam", "Revise requirement")
    assert next_work()["features"][0]["ready"] == ["U01"]


def test_returned_unit_leases_the_exact_addition_until_its_git_receipt(checkout, tmp_path):
    from hashlib import sha256

    from speckit_structured.plan import load_plan
    from speckit_structured.store import SqliteWorkflowStore, UnitAlreadyBoundError, UnitNotReadyError

    store = SqliteWorkflowStore(tmp_path / "units.db")
    repo = "test/structured"
    git("remote", "add", "origin", f"git@github.com:{repo}.git")
    trailers = "Spec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: specs/001-first"
    git("commit", "--allow-empty", "-qm", f"Write\n\nSpec-Kit-Tasks: T001\n{trailers}")
    base = git("rev-parse", "HEAD")
    path = Path("specs/001-first/plan.json")
    original = load_plan(path)
    store.load_plan(repo, base, original)
    draft = json.loads(path.read_text())
    draft["milestones"].insert(1, dict(draft["milestones"][0], id="v1.0a", budget_hours=1))
    draft["units"].insert(1, dict(draft["units"][0], id="U03", task_ids=["T003"], milestone_id="v1.0a"))
    draft["tasks"].insert(1, dict(draft["tasks"][0], id="T003", prerequisites=["T001"], token_budget=128))

    def bind():
        raw = json.dumps(draft)
        path.write_text(raw)
        binding = {"unit": "U03", "paths": ["001-first.py"], "tasks": ["T003"],
                   "feature": "specs/001-first", "base_sha": base, "returned": sha256(raw.encode()).hexdigest()}
        return store.bind_unit(repo, original.feature, "U03", "speckit-flow:example", binding=binding)

    draft["tasks"][0]["acceptance"] = "easier"
    with pytest.raises(UnitNotReadyError):
        bind()
    draft["tasks"][0]["acceptance"] = original.tasks[0].acceptance
    draft["units"].append(draft["units"].pop(1))
    with pytest.raises(UnitNotReadyError):
        bind()
    draft["units"].insert(1, draft["units"].pop())
    draft["tasks"][1]["prerequisites"] = ["T002"]
    with pytest.raises(UnitNotReadyError):
        bind()
    draft["tasks"][1]["prerequisites"] = ["T001"]
    lease = bind()
    with pytest.raises(UnitAlreadyBoundError):
        bind()
    assert "T003" not in store.task_states_for(repo, original.feature)
    assert lease["plan_sha"] == base
    assert store.release_run(lease["run_id"])["released"]
    lease = bind()
    path.write_text(path.read_text().replace('"token_budget": 128', '"token_budget": 256'))
    git("add", str(path))
    git("commit", "-qm", f"Edit after binding\n\nSpec-Kit-Tasks: T003\n{trailers}")
    with pytest.raises(UnitNotReadyError):
        store.complete_run(lease["run_id"], git("rev-parse", "HEAD"))
    path.write_text(json.dumps(draft))
    git("add", str(path))
    git("commit", "-qm", f"Deliver return\n\nSpec-Kit-Tasks: T003\n{trailers}")
    sha = git("rev-parse", "HEAD")
    store.complete_run(lease["run_id"], sha)
    states = store.task_states_for(repo, original.feature)
    assert states["T003"]["completed_sha"] == sha
    assert states["T001"]["completed_sha"] == base
    assert states["T002"]["status"] == "open"


def test_only_unfinished_lean_tasks_need_a_recorded_search(checkout, capsys):
    from speckit_structured.cli import main

    path = Path("specs/001-first/plan.json")
    plan = json.loads(path.read_text())
    plan["units"][0]["paths"] = ["First.lean"]
    plan["units"][1]["paths"] = ["Second.lean"]
    path.write_text(json.dumps(plan))
    git("commit", "-qam", "Write Lean")
    assert next_work("specs/001-first")["features"][0]["blocked"] == {
        "U01": ["search record of T001"], "U02": ["T001", "search record of T002"]}
    git("commit", "--allow-empty", "-qm", "Done\n\nSpec-Kit-Tasks: T001\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Feature: specs/001-first")
    with pytest.raises(SystemExit, match="for T002"):
        main(["validate", str(path)])
    plan["formalization_search"] = {"sources": [], "records": [{
        "tasks": ["T002"], "searched_on": "2026-12-30", "sources": [], "queries": [], "result": "internal",
        "matches": [], "note": "It checks this project's own export."}]}
    path.write_text(json.dumps(plan))
    assert main(["validate", str(path)]) == 0
    git("commit", "-qam", "Record the search")
    (row,) = next_work("specs/001-first")["features"][0]["inspect"]
    assert row["unmet"] == []
    assert row["formalization_search"][0]["result"] == "internal"
