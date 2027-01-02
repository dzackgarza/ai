import json
import os
import subprocess
import sys
from pathlib import Path

from task_fixture import TaskFixture


class ExpiredBindingTest(TaskFixture):
    def test_convergence_recovers_only_its_original_assignment(self):
        repo = "dzackgarza/fixture"
        feature = "001-fixture"
        directory = f"specs/{feature}"
        self.env["SPECKIT_DB"] = f"sqlite:///{self.workspace.parent}/leases.db"
        self.env["PATH"] = str(Path(sys.executable).parent) + os.pathsep + self.env["PATH"]

        def speckit(*args):
            result = subprocess.run(
                ["speckit", *args], cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=30
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            return json.loads(result.stdout)

        plan = {
            "schema_version": "speckit.plan.v1",
            "feature": feature,
            "title": "Fixture",
            "issue": f"{repo}#1",
            "workflow": "owner-sdd",
            "requirements": [{"id": "FR-001", "statement": "Write a file", "acceptance": "Read first/a.txt"}],
            "milestones": [{
                "id": "v1.1", "title": "First file", "deliverable": "A file", "inspect": "Read first/a.txt",
                "acceptance_cmd": "test -f first/a.txt", "budget_hours": 2,
            }],
            "units": [{
                "id": "U01", "task_ids": ["T001"], "paths": ["first/**"], "milestone_id": "v1.1", "budget_hours": 2,
            }],
            "tasks": [{
                "id": "T001", "description": "Write first/a.txt", "requirements": ["FR-001"], "prerequisites": [],
                "acceptance": "Read first/a.txt", "expected_evidence": "File contents",
            }],
        }
        path = self.workspace / directory / "plan.json"
        path.write_text(json.dumps(plan))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Declare the unit")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(directory)
        base = self.git("rev-parse", "HEAD")
        speckit("load", str(path), "--repo", repo, "--sha", base)
        state_path = run / "state.json"
        state = json.loads(state_path.read_text())
        state.update(status="paused", current_step_id="delivery-loop:converge:9")
        state_path.write_text(json.dumps(state))
        terms = {
            "base_sha": base, "feature": directory, "unit": "U01", "tasks": ["T001"], "paths": ["first/**"],
            "budget": {"hours": 2, "milestone": "v1.1", "bound_at": 17000, "trailer_required": True},
        }
        holder = f"speckit-flow:{run.name}"
        expired = speckit("bind", repo, feature, "U01", "--holder", holder, "--binding", json.dumps(terms), "--ttl", "-1")
        binding = run / "binding.json"
        binding.write_text(json.dumps(dict(terms, workflow_run_id=expired["run_id"])))
        edit = self.workspace / "first/a.txt"
        edit.parent.mkdir(exist_ok=True)
        edit.write_text("pending")
        result, recovered = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertNotEqual(recovered["workflow_run_id"], expired["run_id"])
        self.assertEqual(recovered, dict(terms, workflow_run_id=recovered["workflow_run_id"]))
        self.assertEqual(json.loads(binding.read_text()), recovered)
        self.assertEqual(edit.read_text(), "pending")
        active = speckit("status", "--repo", repo, "--feature", feature)[0]["active_runs"]
        self.assertEqual([(row["holder"], row["binding"]) for row in active], [(holder, recovered)])
        self.assertNotEqual(self.flow("bind", run.name)[0].returncode, 0)
