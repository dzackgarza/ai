import json
from contextlib import chdir
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(SCRIPTS))
FLOW = runpy.run_path(str(SCRIPTS / "speckit-flow"))
sys.path.pop(0)


class StatementHandoffTest(unittest.TestCase):
    def setUp(self):
        path = SCRIPTS / "tests/fixtures/allocate-statement/statement-state.json"
        self.statement = json.loads(path.read_text())
        self.statement["status"] = "completed"
        self.inputs = self.statement["inputs"]

    def test_unreadable_or_missing_assignment_is_not_a_legacy_producer(self):
        producer = FLOW["research_binding"](self.statement)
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
            invalid = FLOW["research_binding"](self.statement)
            self.assertIn("assignment_error", invalid)
            self.assertNotIn("solution_module", invalid)

    def test_a_failed_successor_does_not_reactivate_its_predecessor(self):
        producer = FLOW["research_binding"](self.statement)
        producer.update(solution_module="Candidate.Solution", budget="6")
        failed = dict(producer, run_id="aa43", supersedes=producer["run_id"], status="failed")
        result = FLOW["mathematical_action"](
            "dzackgarza/research", {}, producer["feature"], producer["tasks"],
            producer["plan_revision"], producer["domain"], producer["authority"],
            [], [], {".scratch": [producer, failed]}, {},
        )
        self.assertIsInstance(result, FLOW["Stop"])
        self.assertEqual([v["run_id"] for v in result.fields["statement_runs"]], ["aa43"])

    def test_invalid_child_cannot_become_an_unfinishable_parent_obligation(self):
        root = Path(self.enterContext(tempfile.TemporaryDirectory())).resolve()
        self.enterContext(chdir(root))
        project = root / "lean-categories"
        subprocess.run(["git", "init", "-q", str(project)], check=True)
        subprocess.run(["git", "-C", str(project), "remote", "add", "origin",
                        "https://github.com/dzackgarza/lean-categories"], check=True)
        parent = self.statement["run_id"]
        directory = Path(".specify/workflows/runs") / parent
        directory.mkdir(parents=True)
        self.statement["status"] = "paused"
        self.inputs["lean_project"] = str(project)
        self.statement["step_results"]["bind-lean-statement"]["output"]["data"]["project"] = str(project)
        state = directory / "state.json"
        state.write_text(json.dumps(self.statement))
        bind = FLOW["construction_assignment"]
        with self.assertRaisesRegex(SystemExit, "own module"):
            bind(f"construction:{parent}:{self.inputs['statement_module']}:Aux.data")
        unit = f"construction:{parent}:Aux:Aux.data"
        with self.assertRaisesRegex(SystemExit, "Missing construction"):
            bind(unit)
        spec = dict(module="Aux", source="source", type="Type", consumer="application")
        (directory / "premises.json").write_text(json.dumps({"constructions": {"Aux.data": spec}}))
        self.assertEqual(bind(unit)["assignment"], spec)
        self.inputs["block_reason"] = "An explicit owner pause"
        state.write_text(json.dumps(self.statement))
        with self.assertRaisesRegex(SystemExit, "live statement"):
            bind(unit)

    def test_failed_self_reference_is_neither_work_nor_a_completed_assignment(self):
        parent = self.statement["run_id"]
        parents = {parent: self.statement}
        rejected = FLOW["rejected_self_reference"]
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
        self.assertIn("retained for its proof", FLOW["held"](root))
        consumer = runs / "fab7"
        consumer.mkdir()
        inputs = dict(self.inputs, statement_run=self.statement["run_id"])
        proof = dict(run_id=consumer.name, workflow_id="research-task", status="completed", inputs=inputs)
        for revision in ["0" * 40, self.inputs["plan_revision"]]:
            inputs["plan_revision"] = revision
            (consumer / "state.json").write_text(json.dumps(proof))
            reason = FLOW["held"](root)
            if revision != self.inputs["plan_revision"]:
                self.assertIn("retained for its proof", reason)
            else:
                self.assertEqual(reason, "it has uncommitted or untracked files")


if __name__ == "__main__":
    unittest.main()
