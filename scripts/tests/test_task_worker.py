"""Git and SQLite integration for an exhausted task ledger. No provider is contacted."""

import hashlib
import json
import os
import time
import unittest.mock

from task_fixture import TaskFixture


class NativeWorkerTest(TaskFixture):
    def setUp(self):
        with unittest.mock.patch.dict(os.environ, {"GIT_CONFIG_GLOBAL": os.devnull}):
            super().setUp()
        self.env["SPECKIT_DB"] = "sqlite:///" + str(self.workspace.parent / "tasks.db")

    def test_exhausted_worker_cannot_advance(self):
        feature = "specs/001-fixture"
        path = self.workspace / feature / "plan.json"
        plan = json.loads(path.read_text())
        task = next(row for row in plan["tasks"] if row["id"] == "T001")
        task["token_budget"] = 471
        path.write_text(json.dumps(plan))
        directory = self.workspace / ".git/task-workers"
        directory.mkdir(exist_ok=True)
        key = hashlib.sha256(json.dumps([feature, task["id"]]).encode()).hexdigest()
        ledger = directory / f"{key}.json"
        ledger.write_text(json.dumps({"generated": 471}))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Declare task")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(feature, work_unit=feature + ":T001", intake_result="source",
                              feature_directory=feature, task_ids="T001")
        result, view = self.flow("start", "--feature", feature, "--tasks", "T001", feature + ":T001")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(view["run_id"], run.name)
        self.assertNotIn("token_limits", view["bound_unit"]["budget"])
        budget = json.loads((run / "binding.json").read_text())["budget"]
        self.assertEqual(budget["token_limits"], {"T001": 471})
        until = time.monotonic() + 24
        while time.monotonic() < until and not list(run.glob("worker-*.json")):
            time.sleep(.1)
        report = json.loads(next(run.glob("worker-*.json")).read_text())
        self.assertIn("Read the first file", report["outstanding"], report)
        self.assertEqual(json.loads(ledger.read_text()), {"generated": 471})
        result, state = self.flow("next", run.name)
        self.assertEqual(state["worker"], "incomplete")
        self.assertNotIn("token_limits", result.stdout)
        refused, _ = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("implementation is incomplete", refused.stderr)
        self.assertEqual(json.loads(ledger.read_text()), {"generated": 471})
        self.assertEqual(json.loads(path.read_text()), plan)
