"""A signed clerk entry follows exactly the native commits it reviewed."""

import json

from speckit_structured.cli import main
from speckit_structured.convert import convert_itree_tasks_md
from speckit_structured.plan import parse_plan_dict
from speckit_structured.store import SqliteWorkflowStore


def test_clerk_projection_scopes_one_run_across_units(tmp_path, capsys, empty_history):
    path = tmp_path / "workflow.db"
    store = SqliteWorkflowStore(path)
    plan, _ = convert_itree_tasks_md("# Work\n- [ ] T001 A\n- [ ] T002 B\n", "001-check")
    store.load_plan("example/repo", "aaaa111", parse_plan_dict(plan))
    leases = []
    for unit, sha in [("U01", "a"*40), ("U02", "b"*40)]:
        lease = store.bind_unit("example/repo", "001-check", unit, "speckit-flow:run")
        leases.append(lease["run_id"])
        store.complete_run(lease["run_id"], sha)
    assert store.reviewed_runs("other/repo", "run", {"b"*40}) == []
    assert store.reviewed_runs("example/repo", "other", {"b"*40}) == []
    assert set(store.reviewed_runs("example/repo", "run", {"a"*40, "b"*40})) == set(leases)
    code = main(["--db", f"sqlite:///{path}", "verdict", "run", "--native-repo", "example/repo",
                 "--reviewed-commits", "b"*40, "--subject-sha", "c"*40, "--model", "reviewer",
                 "--outcome", "needs_changes", "--report-ref", "clerk:entry:7", "--signed-by", "clerk"])
    assert code == 0
    assert json.loads(capsys.readouterr().out)[0]["run_id"] == leases[1]
    verdict, = store.status()[0]["latest_verdicts"]
    assert verdict["report_ref"] == "clerk:entry:7"
    assert verdict["subject_sha"] == "c"*40
    assert verdict["outcome"] == "needs_changes"
