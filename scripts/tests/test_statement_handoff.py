import json
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
FLOW = SCRIPTS.parent / "spec-kit/workflows/formal/.lake/build/bin/flow"


class Refused(Exception):
    pass


def read(name, payload, cwd=None):
    done = subprocess.run(
        [str(FLOW), "speckit", "read", name], input=json.dumps(payload), capture_output=True, text=True, cwd=cwd,
    )
    if done.returncode:
        raise Refused(done.stderr.strip())
    return json.loads(done.stdout)


class StatementHandoffTest(unittest.TestCase):
    def setUp(self):
        path = SCRIPTS / "tests/fixtures/allocate-statement/statement-state.json"
        self.statement = json.loads(path.read_text())
        self.statement["status"] = "completed"
        self.inputs = self.statement["inputs"]

    def test_unreadable_or_missing_assignment_is_not_a_legacy_producer(self):
        producer = read("research-binding", {"state": self.statement})
        self.assertNotIn("legacy_statement", producer)
        self.assertNotIn("solution_module", producer)
        for budget, module in [("0", "Solution"), ("21", "Solution"), ("6", "Bad..Name")]:
            self.statement["step_results"]["record-proof-assignment"] = {
                "type": "shell",
                "status": "completed",
                "output": {
                    "exit_code": 0,
                    "stdout": "",
                    "stderr": "",
                    "data": {"solution_module": module, "budget": budget},
                },
            }
            invalid = read("research-binding", {"state": self.statement})
            self.assertIn("assignment_error", invalid)
            self.assertNotIn("solution_module", invalid)

    def test_a_failed_successor_does_not_reactivate_its_predecessor(self):
        producer = read("research-binding", {"state": self.statement})
        producer.update(solution_module="Candidate.Solution", budget="6")
        failed = dict(producer, run_id="aa43", supersedes=producer["run_id"], status="failed")
        result = read("mathematical-action", {
            "feature": producer["feature"], "task": producer["tasks"], "revision": producer["plan_revision"],
            "domain": producer["domain"], "authority": producer["authority"], "open_runs": [], "refusals": [],
            "bindings": {".scratch": [producer, failed]}, "accepted": {},
        })
        self.assertNotIn("action", result)
        self.assertEqual([v["run_id"] for v in result["stop"]["statement_runs"]], ["aa43"])

    def test_invalid_child_cannot_become_an_unfinishable_parent_obligation(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        project = root / "lean-categories"
        subprocess.run(["git", "init", "-q", str(project)], check=True)
        subprocess.run(["git", "-C", str(project), "remote", "add", "origin",
                        "https://github.com/dzackgarza/lean-categories"], check=True)
        parent = self.statement["run_id"]
        directory = root / ".specify/workflows/runs" / parent
        directory.mkdir(parents=True)
        self.statement["status"] = "paused"
        self.inputs["lean_project"] = str(project)
        self.statement["step_results"]["bind-lean-statement"]["output"]["data"]["project"] = str(project)
        state = directory / "state.json"
        state.write_text(json.dumps(self.statement))
        def bind(unit):
            return read("construction-assignment", {"unit": unit}, root)

        with self.assertRaisesRegex(Refused, "own module"):
            bind(f"construction:{parent}:{self.inputs['statement_module']}:Aux.data")
        unit = f"construction:{parent}:Aux:Aux.data"
        with self.assertRaisesRegex(Refused, "Missing construction"):
            bind(unit)
        spec = dict(module="Aux", source="source", type="Type", consumer="application")
        (directory / "premises.json").write_text(json.dumps({"constructions": {"Aux.data": spec}}))
        self.assertEqual(bind(unit)["assignment"], spec)
        self.inputs["block_reason"] = "An explicit owner pause"
        state.write_text(json.dumps(self.statement))
        with self.assertRaisesRegex(Refused, "live statement"):
            bind(unit)

    def test_a_statement_needs_each_assigned_construction_in_its_dependency_export(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        project = root / "lean-categories"
        subprocess.run(["git", "init", "-q", str(project)], check=True)
        commit = ["git", "-C", str(project), "-c", "user.name=t", "-c", "user.email=t@example.invalid", "-c", "core.hooksPath=/dev/null", "commit",
                  "-q", "--allow-empty", "-m", "source"]
        subprocess.run(commit, check=True)
        revision = subprocess.check_output(["git", "-C", str(project), "rev-parse", "HEAD"], text=True).strip()
        parent = self.statement["run_id"]
        runs = root / ".specify/workflows/runs"
        directory = runs / parent
        (directory / "lean-statement").mkdir(parents=True)
        self.statement["status"] = "paused"
        self.inputs["lean_project"] = str(project)
        bound = self.statement["step_results"]["bind-lean-statement"]["output"]["data"]
        bound["project"] = str(project)
        (directory / "state.json").write_text(json.dumps(self.statement))
        spec = dict(module="Aux", source="source", type="Type", consumer="application")
        (directory / "premises.json").write_text(json.dumps({"constructions": {"Aux.data": spec}}))

        def check():
            done = subprocess.run(
                [str(FLOW), "speckit", "statement-constructions", parent], capture_output=True, text=True, cwd=root,
            )
            return done.returncode, done.stderr

        code, refusal = check()
        self.assertNotEqual(code, 0)
        self.assertIn("Missing checked construction: Aux.data", refusal)
        frozen = dict(name="Aux.data", target=bound["proposition"], assignment=spec)
        published = dict(verified=True, project=str(project), revision=revision)
        child = dict(
            run_id="c0c0", workflow_id="statement-construction", status="completed",
            inputs={"work_unit": f"construction:{parent}:Aux:Aux.data"},
            step_results={
                "bind-parent": {"output": {"data": frozen}},
                "verify-construction": {"output": {"data": published}},
            },
        )
        (runs / "c0c0").mkdir()
        (runs / "c0c0/state.json").write_text(json.dumps(child))
        export = directory / "lean-statement/statement.ndjson"
        names = [{"in": 1, "str": {"pre": 0, "str": "Aux"}}, {"in": 2, "str": {"pre": 1, "str": "data"}}]
        export.write_text("".join(json.dumps(row) + "\n" for row in names + [{"def": {"name": 1}}]))
        code, refusal = check()
        self.assertNotEqual(code, 0)
        self.assertIn("Missing from the checked proposition's dependency export: Aux.data", refusal)
        export.write_text("".join(json.dumps(row) + "\n" for row in names + [{"def": {"name": 2}}]))
        code, refusal = check()
        self.assertEqual(code, 0, refusal)

    def test_failed_self_reference_is_neither_work_nor_a_completed_assignment(self):
        parent = self.statement["run_id"]
        parents = {parent: self.statement}
        def rejected(child, parents):
            return read("rejected-self-reference", {"child": child, "parents": parents})

        unit = f"construction:{parent}:{self.inputs['statement_module']}:Aux.data"
        failed = {"type": "shell", "status": "failed"}
        child = dict(workflow_id="statement-construction", inputs={"work_unit": unit},
                     status="failed", current_step_id="bind-parent", step_results={"bind-parent": failed})
        self.assertTrue(rejected(child, parents))
        self.assertFalse(rejected(child, {}))
        self.assertFalse(rejected(dict(child, inputs={"work_unit": f"construction:{parent}:Aux:Aux.data"}), parents))
        self.assertFalse(rejected(dict(child, status="completed"), parents))
        self.assertFalse(rejected(dict(child, current_step_id="verify-construction"), parents))
        self.assertFalse(rejected(dict(child, step_results={"bind-parent": failed, "construct": {}}), parents))
        self.assertEqual(child["status"], "failed")

    def test_only_the_same_completed_proof_releases_the_retention_hold(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory()))
        subprocess.run(["git", "init", "-q", str(root)], check=True)
        (root / "unrelated-work.md").write_text("preserve\n")
        runs = root / ".specify/workflows/runs"
        producer = runs / self.statement["run_id"]
        producer.mkdir(parents=True)
        (producer / "state.json").write_text(json.dumps(self.statement))
        self.assertIn("retained for its proof", read("held", {"worktree": str(root)}))
        consumer = runs / "fab7"
        consumer.mkdir()
        inputs = dict(self.inputs, statement_run=self.statement["run_id"])
        proof = dict(run_id=consumer.name, workflow_id="research-task", status="completed", inputs=inputs)
        for revision in ["0" * 40, self.inputs["plan_revision"]]:
            inputs["plan_revision"] = revision
            (consumer / "state.json").write_text(json.dumps(proof))
            reason = read("held", {"worktree": str(root)})
            if revision != self.inputs["plan_revision"]:
                self.assertIn("retained for its proof", reason)
            else:
                self.assertEqual(reason, "it has uncommitted or untracked files")


if __name__ == "__main__":
    unittest.main()
