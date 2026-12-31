from __future__ import annotations



def test_state_listing_tracks_latest_plan_membership(tmp_path: Path, empty_history) -> None:
    provider, _ = _two_feature_plans()
    store = SqliteWorkflowStore(tmp_path / "membership.db")
    original = parse_plan_json(json.dumps(provider))
    replacement = parse_plan_json(json.dumps(provider).replace("T001", "T121"))
    store.load_plan("provider", "aaabbbb", original)
    store.load_plan("provider", "cccdddd", replacement)
    assert set(store.task_states_for("provider", original.feature)) == {"T121"}


def test_binding_round_trip_and_expiry(tmp_path: Path, empty_history) -> None:
    from speckit_structured.store import RunNotFoundError, WorkflowStoreError
    provider, _ = _two_feature_plans()
    plan = parse_plan_json(json.dumps(provider))
    store = SqliteWorkflowStore(tmp_path / "leases.db")
    store.load_plan("provider", "aaa1111", plan)
    unit = store.ready_units()[0]
    binding = {
        "unit": unit["unit_id"], "tasks": unit["task_ids"], "paths": unit["paths"],
        "feature": f"specs/{plan.feature}", "base_sha": "aaa1111",
    }
    with pytest.raises(WorkflowStoreError, match="does not match"):
        store.bind_unit("provider", plan.feature, unit["unit_id"], "worker", binding={**binding, "tasks": []})
    lease = store.bind_unit("provider", plan.feature, unit["unit_id"], "worker", binding=binding)
    assert store.status()[0]["active_runs"][0]["binding"] == {**binding, "workflow_run_id": lease["run_id"]}
    store.release_run(lease["run_id"])
    stale = store.bind_unit("provider", plan.feature, unit["unit_id"], "worker", ttl_seconds=-1)
    with pytest.raises(RunNotFoundError):
        store.complete_run(stale["run_id"], completed_sha="bad")
    assert store.ready_units() == [unit]


def test_reacquire_expired_binding_keeps_the_original_terms(tmp_path: Path, empty_history) -> None:
    from speckit_structured.store import RunNotFoundError, UnitAlreadyBoundError, UnitNotReadyError

    plan = parse_plan_json(json.dumps(_two_feature_plans()[0]))
    store = SqliteWorkflowStore(tmp_path / "reacquire.db")
    store.load_plan("provider", "aaa1111", plan)
    unit = store.ready_units()[0]
    holder = "speckit-flow:writer"
    terms = {"hours": 1, "bound_at": 17000, "earlier_hours": 0.25}
    initial = {
        "unit": unit["unit_id"], "tasks": unit["task_ids"], "paths": unit["paths"],
        "feature": f"specs/{plan.feature}", "base_sha": "aaa1111", "budget": terms,
    }

    def bind(record, actor=holder, ttl=3600):
        return store.bind_unit("provider", plan.feature, unit["unit_id"], actor, ttl, record)["run_id"]

    old = bind(initial, ttl=-1)
    resume = dict(initial, workflow_run_id=old, budget=dict(terms, paused=11, stopped={"by": "blocked", "since": 17100}))
    with pytest.raises(RunNotFoundError):
        store.complete_run(old, "aaa1111")
    with pytest.raises(UnitNotReadyError):
        bind(resume, actor="speckit-flow:other")
    for change in ({"base_sha": "other"}, {"budget": dict(terms, hours=2)}, {"budget": dict(terms, bound_at=18000)},
                   {"budget": dict(terms, earlier_hours=0)}, {"workflow_run_id": "absent"}):
        with pytest.raises(UnitNotReadyError):
            bind({**resume, **change})
    new = bind(resume)
    assert new != old
    assert store.status()[0]["active_runs"][0]["binding"] == dict(resume, workflow_run_id=new)
    with pytest.raises(UnitAlreadyBoundError):
        bind(resume)
    with pytest.raises(RunNotFoundError):
        store.complete_run(old, "aaa1111")
    store.release_run(new)
    for stale in (old, new):
        with pytest.raises(UnitNotReadyError):
            bind(dict(resume, workflow_run_id=stale))
    assert store.ready_units() == [unit]


def test_shared_issue_resolves_by_task_and_blocks_ambiguous_ids(tmp_path: Path, empty_history) -> None:
    provider, consumer = _two_feature_plans()
    store = SqliteWorkflowStore(tmp_path / "shared.db")
    plan = parse_plan_json(json.dumps(provider))
    store.load_plan("first", "aaa1111", plan)
    store.load_plan("consumer", "bbb2222", parse_plan_json(json.dumps(consumer)))
    for repo, feature in [("first", plan.feature), ("consumer", "010-shared-memory-database")]:
        run = store.bind_unit(repo, feature, "U01", holder="test")
        store.complete_run(run["run_id"], completed_sha="abc1234", evidence={})
    other = parse_plan_json(json.dumps(provider).replace("T001", "T121"))
    store.load_plan("second", "ccc3333", other)
    assert [u["unit_id"] for u in store.ready_units(repo="consumer")] == ["U02"]
    store.load_plan("third", "ddd4444", plan)
    assert store.ready_units(repo="consumer") == []


def test_generated_ids_reserve_later_explicit_ids() -> None:
    plan, states = convert_itree_tasks_md(
        "# Mixed\n- [ ] Unnumbered\n- [X] T001 Explicit\n", feature="005-mixed"
    )
    assert [task["id"] for task in plan["tasks"]] == ["T002", "T001"]
    assert states["T001"]["status"] == "completed"
    assert states["T002"]["status"] == "open"
import json
import subprocess
import sys
from pathlib import Path

import pytest

from speckit_structured.cli import main
from speckit_structured.convert import convert_itree_tasks_md
from speckit_structured.plan import (
    PlanCycleError,
    PlanIntegrityError,
    parse_plan_json,
)
from speckit_structured.render import (
    render_graph_dot,
    render_graph_mermaid,
    render_tasks_markdown,
    render_workstreams_markdown,
)
from speckit_structured.store import (
    SqliteWorkflowStore,
    UnitAlreadyBoundError,
    UnitNotReadyError,
)


def _two_feature_plans() -> tuple[dict[str, object], dict[str, object]]:
    provider = {
        "schema_version": "speckit.plan.v1",
        "feature": "002-memory-database",
        "title": "Memory database",
        "issue": "dzackgarza/agent-conversations#8",
        "workflow": "owner-sdd",
        "requirements": [
            {
                "id": "FR-DB-1",
                "statement": "Cluster serves PostgreSQL 18 on rack.",
                "acceptance": "memory status exits 0",
            }
        ],
        "milestones": [
            {
                "id": "v1.1",
                "title": "Cluster live",
                "deliverable": "PG18 cluster on rack",
                "inspect": "ssh rack memory status",
                "acceptance_cmd": "just _accept-db",
                "budget_hours": 4,
            }
        ],
        "units": [
            {
                "id": "U01",
                "milestone_id": "v1.1",
                "paths": ["src/memory_db/storage.py"],
                "budget_hours": 2,
                "agent_class": "standard",
                "task_ids": ["T001"],
            }
        ],
        "tasks": [
            {
                "id": "T001",
                "description": "Provision PostgreSQL 18 cluster",
                "prerequisites": [],
                "requirements": ["FR-DB-1"],
                "acceptance": "memory status exits 0",
                "expected_evidence": "status output",
            }
        ],
    }

    consumer = {
        "schema_version": "speckit.plan.v1",
        "feature": "010-shared-memory-database",
        "title": "Shared memory database",
        "issue": "dzackgarza/coordinator#17",
        "workflow": "owner-sdd",
        "requirements": [
            {
                "id": "FR-001",
                "statement": "Coordinator accepts cluster delivery.",
                "acceptance": "just _accept-010-cluster",
            }
        ],
        "milestones": [
            {
                "id": "v1.1",
                "title": "Cluster accepted",
                "deliverable": "Verified cluster",
                "inspect": "ssh rack memory status",
                "acceptance_cmd": "just _accept-010-cluster",
                "budget_hours": 4,
            }
        ],
        "units": [
            {
                "id": "U01",
                "milestone_id": "v1.1",
                "paths": ["specs/010-shared-memory-database/plan.json"],
                "budget_hours": 1,
                "agent_class": "standard",
                "task_ids": ["T001"],
            },
            {
                "id": "U02",
                "milestone_id": "v1.1",
                "paths": ["specs/010-shared-memory-database/plan.json"],
                "budget_hours": 1,
                "agent_class": "standard",
                "task_ids": ["T002"],
            },
        ],
        "tasks": [
            {
                "id": "T001",
                "description": "Dispatch cluster provisioning",
                "prerequisites": [],
                "requirements": ["FR-001"],
                "acceptance": "worker run created",
                "expected_evidence": "run id",
            },
            {
                "id": "T002",
                "description": "Accept cluster after upstream T001 lands",
                "prerequisites": [
                    "T001",
                    {"issue": "dzackgarza/agent-conversations#8", "task": "T001"},
                ],
                "requirements": ["FR-001"],
                "acceptance": "memory status exits 0",
                "expected_evidence": "status output",
            },
        ],
    }
    return provider, consumer


def test_cross_repo_readiness_lease_completion_and_verdict(tmp_path: Path, empty_history) -> None:
    provider_dict, consumer_dict = _two_feature_plans()
    provider_plan = parse_plan_json(json.dumps(provider_dict))
    consumer_plan = parse_plan_json(json.dumps(consumer_dict))

    store = SqliteWorkflowStore(tmp_path / "workflow.db")
    store.load_plan("dzackgarza/agent-conversations", "aaaa111", provider_plan)
    store.load_plan("dzackgarza/coordinator", "bbbb222", consumer_plan)

    ready = store.ready_units(repo="dzackgarza/coordinator")
    assert [u["unit_id"] for u in ready] == ["U01"]

    with pytest.raises(UnitNotReadyError):
        store.bind_unit("dzackgarza/coordinator", "010-shared-memory-database", "U02", holder="agent-a")

    run1 = store.bind_unit(
        "dzackgarza/coordinator", "010-shared-memory-database", "U01", holder="agent-a"
    )
    live = store.status(repo="dzackgarza/coordinator")[0]
    assert live["active_runs"][0]["started_at"]
    assert sum(m["total"] for m in live["milestones"].values()) == live["total"]
    with pytest.raises(UnitAlreadyBoundError):
        store.bind_unit(
            "dzackgarza/coordinator", "010-shared-memory-database", "U01", holder="agent-b"
        )

    store.complete_run(run1["run_id"], completed_sha="cccc333", evidence={"run": "worker-1"})
    assert store.ready_units(repo="dzackgarza/coordinator") == []

    prov_run = store.bind_unit(
        "dzackgarza/agent-conversations", "002-memory-database", "U01", holder="agent-db"
    )
    store.complete_run(prov_run["run_id"], completed_sha="dddd444", evidence={"status": "ok"})

    ready_after = store.ready_units(repo="dzackgarza/coordinator")
    assert [u["unit_id"] for u in ready_after] == ["U02"]

    run2 = store.bind_unit(
        "dzackgarza/coordinator", "010-shared-memory-database", "U02", holder="agent-c"
    )
    store.record_verdict(
        run_id=run2["run_id"],
        subject_sha="eeee555",
        reviewer_model="claude-opus",
        outcome="accepted",
        report_ref="clerk:v-1",
        signed_by="clerk",
    )
    store.complete_run(run2["run_id"], completed_sha="eeee555", evidence={"status": "verified"})

    summary = store.status(repo="dzackgarza/coordinator", feature="010-shared-memory-database")
    assert len(summary) == 1
    row = summary[0]
    assert row["completed"] == 2
    assert row["total"] == 2
    assert row["latest_verdicts"][0]["outcome"] == "accepted"


def test_a_read_for_one_repository_parses_the_plans_of_that_repository_only(
    tmp_path: Path, empty_history, monkeypatch
) -> None:
    from speckit_structured import store as stores

    provider, consumer = (parse_plan_json(json.dumps(plan)) for plan in _two_feature_plans())
    store = SqliteWorkflowStore(tmp_path / "workflow.db")
    store.load_plan("dzackgarza/agent-conversations", "aaaa111", provider)
    store.load_plan("dzackgarza/coordinator", "bbbb222", consumer)
    for repo, plan in (("dzackgarza/coordinator", consumer), ("dzackgarza/agent-conversations", provider)):
        run = store.bind_unit(repo, plan.feature, "U01", holder="agent-a")
        store.complete_run(run["run_id"], completed_sha="cccc333")
    rows, ready = store.status(), store.ready_units()
    parsed = []
    parse = stores.parse_plan_dict
    monkeypatch.setattr(stores, "parse_plan_dict", lambda raw: parsed.append(raw["feature"]) or parse(raw))

    repo = "dzackgarza/coordinator"
    assert store.status(repo=repo) == [row for row in rows if row["repo"] == repo]
    assert store.ready_units(repo=repo) == [unit for unit in ready if unit["repo"] == repo]
    assert [unit["unit_id"] for unit in store.ready_units(repo=repo)] == ["U02"]
    assert parsed == [consumer.feature] * 3


def test_plan_rejects_cycles_and_unassigned_tasks() -> None:
    _, consumer = _two_feature_plans()
    tasks = consumer["tasks"]
    assert isinstance(tasks, list)
    tasks[0]["prerequisites"] = ["T002"]
    with pytest.raises(PlanCycleError):
        parse_plan_json(json.dumps(consumer))

    _, broken = _two_feature_plans()
    units = broken["units"]
    assert isinstance(units, list)
    units.pop()
    with pytest.raises(PlanIntegrityError):
        parse_plan_json(json.dumps(broken))


def test_one_way_renderers_reflect_live_task_states(tmp_path: Path) -> None:
    _, consumer_dict = _two_feature_plans()
    plan = parse_plan_json(json.dumps(consumer_dict))
    evidence = {"resolved": [{"kind": "commit", "sha": "abc1234"}]}
    states = {"T001": {"status": "completed", "completed_sha": "abc1234", "evidence": evidence}}

    md = render_tasks_markdown(plan, states)
    records = [json.loads(line.partition(" = ")[2]) for line in md.splitlines() if line.startswith("    evidence = ")]
    assert records == [evidence, {"pending": plan.tasks[1].expected_evidence}]
    assert "GENERATED FROM plan.json" in md
    assert "- [x] T001" in md
    assert "- [ ] T002" in md
    assert "dzackgarza/agent-conversations#8:T001" in md

    dot = render_graph_dot(plan, states)
    assert "digraph" in dot
    assert '"T001" -> "T002"' in dot

    mmd = render_graph_mermaid(plan, states)
    assert "flowchart TD" in mmd
    assert "T001 --> T002" in mmd

    board = render_workstreams_markdown(
        [
            {
                "repo": "dzackgarza/coordinator",
                "feature": "010-shared-memory-database",
                "title": "Shared memory database",
                "issue": "dzackgarza/coordinator#17",
                "completed": 1,
                "total": 2,
                "in_progress": 0,
                "ready_units": ["U02"],
                "active_runs": [],
            }
        ]
    )
    assert "GENERATED FROM workflow database" in board
    assert "1/2" in board
    assert "U02" in board


def test_convert_itree_v1_tasks_md_losslessly() -> None:
    sample_md = """# Tasks for [one shared memory database](https://github.com/dzackgarza/coordinator/issues/17)

<!-- itree-task-document:v1:start -->
## Milestone v1.1: Plans updated
Deliverable: four plans updated
Inspect: read each issue body
Acceptance: just _accept-plans
### Unit 1: T001
Paths: specs/010-shared-memory-database/tasks.md
Budget: 2h
Focused preparation: just _prepare-test first
- [x] T001 id = "T001"
    order = 0
    prerequisites = []
    requirements = ["FR-001"]
    evidence = {"pending":"issue comment"}
    goals = []
    description = "Update first plan"
    acceptance = "First plan updated"
### Unit 2: T002
Paths: specs/010-shared-memory-database/tasks.md
Budget: 1h
- [ ] T002 id = "T002"
    order = 1
    prerequisites = ["T001","dzackgarza/agent-conversations#8:T004"]
    requirements = ["FR-001"]
    evidence = {"pending":"status output"}
    goals = []
    description = "Verify cluster"
    acceptance = "Cluster verified"
## Milestone v1.2: Second milestone
Deliverable: second deliverable
Inspect: ssh rack second-check
Acceptance: just _accept-second
### Unit 3: T003
Paths: specs/010-shared-memory-database/tasks.md
Budget: 2h
- [ ] T003 id = "T003"
    order = 2
    prerequisites = ["T002"]
    requirements = ["FR-001"]
    evidence = {"pending":"second output"}
    goals = []
    description = "Run second check"
    acceptance = "Second check passes"
<!-- itree-task-document:v1:end -->
"""
    plan_dict, initial_states = convert_itree_tasks_md(
        sample_md, feature="010-shared-memory-database"
    )
    plan = parse_plan_json(json.dumps(plan_dict))

    assert plan.issue == "dzackgarza/coordinator#17"
    assert [m.id for m in plan.milestones] == ["v1.1", "v1.2"]
    assert plan.milestones[1].deliverable == "second deliverable"
    assert plan.milestones[1].inspect == "ssh rack second-check"
    assert plan.milestones[1].acceptance_cmd == "just _accept-second"
    assert [u.id for u in plan.units] == ["U01", "U02", "U03"]
    assert plan.units[0].budget_hours == 2
    wire = plan.to_dict()
    assert wire["units"][0]["focused_preparation"] == "just _prepare-test first"
    assert "focused_preparation" not in wire["units"][1]
    view = render_tasks_markdown(parse_plan_json(json.dumps(wire)), initial_states)
    assert view.splitlines().count("Focused preparation: just _prepare-test first") == 1
    assert len(plan.tasks[1].prerequisites) == 2
    assert initial_states["T001"]["status"] == "completed"
    assert initial_states["T002"]["status"] == "open"


def test_cli_end_to_end_with_sqlite_db(tmp_path: Path) -> None:
    provider_dict, _ = _two_feature_plans()
    def git(*args):
        return subprocess.check_output(["git", *args], cwd=tmp_path, text=True).strip()

    git("init", "-q")
    git("config", "user.name", "Test")
    git("config", "user.email", "test@example.invalid")
    git("config", "core.hooksPath", "/dev/null")
    git("config", "commit.gpgsign", "false")
    git("remote", "add", "origin", "git@github.com:dzackgarza/agent-conversations.git")
    plan_path = tmp_path / "specs/002-memory-database/plan.json"
    plan_path.parent.mkdir(parents=True)
    plan_path.write_text(json.dumps(provider_dict), encoding="utf-8")
    git("add", "specs")
    git("commit", "-qm", "Plan")
    base = git("rev-parse", "HEAD")
    db_url = f"sqlite:///{tmp_path / 'cli.db'}"

    def run_cli(*args: str) -> subprocess.CompletedProcess[str]:
        return subprocess.run(
            [sys.executable, "-m", "speckit_structured.cli", "--db", db_url, *args],
            cwd=tmp_path,
            capture_output=True,
            text=True,
            check=False,
        )

    assert run_cli("validate", str(plan_path)).returncode == 0
    assert (
        run_cli("load", str(plan_path), "--repo", "dzackgarza/agent-conversations", "--sha", base,
                "--states-json", '{"T001":{"status":"completed"}}')
        .returncode
        == 0
    )

    ready_proc = run_cli("ready", "--repo", "dzackgarza/agent-conversations")
    assert ready_proc.returncode == 0, ready_proc.stderr
    ready_payload = json.loads(ready_proc.stdout)
    assert [u["unit_id"] for u in ready_payload] == ["U01"]

    bind_proc = run_cli(
        "bind", "dzackgarza/agent-conversations", "002-memory-database", "U01", "--holder", "cli-test"
    )
    assert bind_proc.returncode == 0, bind_proc.stderr
    run_id = json.loads(bind_proc.stdout)["run_id"]

    assert run_cli("complete", run_id, "--sha", base).returncode != 0
    trailers = "\n\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Tasks: T001\nSpec-Kit-Feature: specs/"
    git("commit", "--allow-empty", "-qm", "Other" + trailers + "other")
    assert run_cli("complete", run_id, "--sha", git("rev-parse", "HEAD")).returncode != 0
    git("commit", "--allow-empty", "-qm", "Implement" + trailers + "002-memory-database")
    done = git("rev-parse", "HEAD")
    done_proc = run_cli("complete", run_id, "--sha", done)
    assert done_proc.returncode == 0, done_proc.stderr

    status_proc = run_cli("status", "--repo", "dzackgarza/agent-conversations")
    assert status_proc.returncode == 0, status_proc.stderr
    status_payload = json.loads(status_proc.stdout)
    assert status_payload[0]["completed"] == 1
    assert status_payload[0]["total"] == 1
    git("commit", "--allow-empty", "-qm", "Unrelated change")
    status = run_cli("status", "--repo", "dzackgarza/agent-conversations")
    assert json.loads(status.stdout)[0]["plan_sha"] == done
    git("commit", "--allow-empty", "-qm", "Reopen\n\nThis reverts commit " + done + ".")
    status = run_cli("status", "--repo", "dzackgarza/agent-conversations")
    assert json.loads(status.stdout)[0]["completed"] == 0
    git("commit", "--allow-empty", "-qm", "Restore" + trailers + "002-memory-database")
    assert json.loads(run_cli("ready", "--repo", "dzackgarza/agent-conversations").stdout) == []


def test_convert_uppercase_checkbox_and_unnumbered_checklist() -> None:
    itree_upper = """# Tasks for uppercase check

<!-- itree-task-document:v1:start -->
## Milestone v1.0: Uppercase
Deliverable: uppercase check
Inspect: echo ok
Acceptance: echo ok
### Unit 1: T121
Paths: src/a.py
Budget: 1h
- [X] T121 id = "T121"
    order = 0
    prerequisites = []
    requirements = []
    evidence = {"pending":"ok"}
    goals = []
    description = "Completed task with uppercase X"
    acceptance = "done"
<!-- itree-task-document:v1:end -->
"""
    plan_u, states_u = convert_itree_tasks_md(itree_upper, feature="003-shared-rendering")
    assert len(plan_u["tasks"]) == 1
    assert states_u["T121"]["status"] == "completed"

    unnumbered = """# Tasks for plain checklist

- [x] First unnumbered item
- [ ] Second unnumbered item
"""
    plan_p, states_p = convert_itree_tasks_md(unnumbered, feature="004-platform-api-only")
    assert [t["id"] for t in plan_p["tasks"]] == ["T001", "T002"]
    assert states_p["T001"]["status"] == "completed"
    assert states_p["T002"]["status"] == "open"


SOURCE = {"id": "tauceti", "repository": "TauCetiProject/TauCeti", "revision": "454fb9b", "license": "Apache-2.0",
          "toolchain": "Lean 4.38.0-rc2", "use": "require", "compiles": "unknown"}
PARTIAL = {"tasks": ["T001"], "searched_on": "2026-12-30", "sources": ["tauceti"], "queries": ["root lattice"],
           "result": "partial", "note": "the converse",
           "matches": [{"source": "tauceti", "path": "TauCeti/Root.lean", "declaration": "isRootLattice"}]}
INTERNAL = {"tasks": ["T002"], "searched_on": "2026-12-30", "sources": [], "queries": [], "result": "internal",
            "matches": [], "note": "names this project's own registry entry"}


def _lean_plan(*records: dict) -> dict:
    _, plan = _two_feature_plans()
    plan["units"][0]["paths"] = ["Lattices/Root.lean"]
    plan["units"][1]["paths"] = ["Lattices/Registry.lean"]
    plan["tasks"][1]["prerequisites"] = ["T001"]
    if records:
        plan["formalization_search"] = {"sources": [SOURCE], "records": list(records)}
    return plan


def test_lean_unit_without_a_recorded_search_cannot_be_bound(tmp_path: Path, empty_history) -> None:
    store = SqliteWorkflowStore(tmp_path / "workflow.db")
    repo, feature = "dzackgarza/coordinator", "010-shared-memory-database"
    store.load_plan(repo, "aaaa111", parse_plan_json(json.dumps(_lean_plan())))
    assert store.ready_units(repo=repo) == []
    with pytest.raises(UnitNotReadyError, match="no recorded search for existing formalizations for T001"):
        store.bind_unit(repo, feature, "U01", holder="agent-a")

    store.load_plan(repo, "bbbb222", parse_plan_json(json.dumps(_lean_plan(PARTIAL))))
    (ready,) = store.ready_units(repo=repo)
    (record,) = ready["formalization_search"]
    assert (record["result"], record["note"], record["matches"][0]["source"]) == ("partial", "the converse", SOURCE)
    store.bind_unit(repo, feature, "U01", holder="agent-a")


def test_validate_refuses_an_open_lean_task_without_a_recorded_search(tmp_path: Path, capsys) -> None:
    path = tmp_path / "plan.json"
    path.write_text(json.dumps(_lean_plan(PARTIAL)))
    with pytest.raises(SystemExit, match="for T002"):
        main(["validate", str(path)])
    path.write_text(json.dumps(_lean_plan(PARTIAL, INTERNAL)))
    assert main(["validate", str(path)]) == 0
    capsys.readouterr()
    plan = parse_plan_json(path.read_text())
    assert parse_plan_json(json.dumps(plan.to_dict())) == plan


@pytest.mark.parametrize(("record", "message"), [
    ({**PARTIAL, "matches": []}, "matches are listed"),
    ({**PARTIAL, "note": ""}, "what remains"),
    ({**PARTIAL, "queries": []}, "the queries"),
    ({**PARTIAL, "sources": ["stacks"]}, "unknown source stacks"),
    ({**PARTIAL, "searched_on": "last week"}, "ISO date"),
    ({**PARTIAL, "tasks": ["T009"]}, "unknown task T009"),
    ({**INTERNAL, "tasks": ["T001"], "note": ""}, "why no published result"),
    ({**INTERNAL, "tasks": ["T001"], "result": "recorded", "note": ""}, "where the repository names"),
    ({**PARTIAL, "result": "candidates"}, "result is one of"),
])
def test_a_search_record_that_says_too_little_is_rejected(record: dict, message: str) -> None:
    with pytest.raises(PlanIntegrityError, match=message):
        parse_plan_json(json.dumps(_lean_plan(record, INTERNAL)))
