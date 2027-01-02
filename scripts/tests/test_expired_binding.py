import json
import sqlite3
import subprocess
from datetime import datetime, timedelta
from pathlib import Path

from task_fixture import TaskFixture


class ExpiredBindingTest(TaskFixture):
    def test_convergence_cannot_reopen_a_failed_assignment(self):
        self.exercise_assignment("late")

    def test_receipt_before_deadline_completes_the_assignment(self):
        self.exercise_assignment("on_time")

    def test_release_then_fresh_bind_preserves_the_task_deadline(self):
        self.exercise_assignment("rebind")

    def exercise_assignment(self, scenario):
        repo = "dzackgarza/fixture"
        feature = "001-fixture"
        directory = f"specs/{feature}"
        database = self.workspace.parent / "leases.db"
        self.env["SPECKIT_DB"] = f"sqlite:///{database}"
        command = Path(__file__).resolve().parents[1] / "speckit"

        def speckit(*args, refused=False):
            result = subprocess.run(
                [command, *args], cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=30
            )
            if refused:
                self.assertNotEqual(result.returncode, 0, args)
                return result.stderr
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
        bind = ("bind", repo, feature, "U01", "--holder", holder)
        self.assertIn("--ttl", speckit(*bind, "--ttl", "3600", refused=True))
        initial = speckit(*bind, "--binding", json.dumps(terms))
        lease = initial["run_id"]
        start = datetime.fromisoformat(initial["created_at"])
        estimate = timedelta(hours=plan["units"][0]["budget_hours"])
        self.assertEqual(datetime.fromisoformat(initial["lease_expires_at"]), start + estimate)
        if scenario == "rebind":
            with sqlite3.connect(database) as db:
                db.execute("""UPDATE runs SET
                    created_at=strftime('%Y-%m-%dT%H:%M:%f000+00:00',created_at,'-1 hour'),
                    lease_expires_at=strftime('%Y-%m-%dT%H:%M:%f000+00:00',lease_expires_at,'-1 hour')
                    WHERE run_id=?""", (lease,))
                original = db.execute("SELECT lease_expires_at FROM runs WHERE run_id=?", (lease,)).fetchone()[0]
            speckit("release", lease)
            speckit("load", str(path), "--repo", repo, "--sha", base)
            fresh = speckit("bind", repo, feature, "U01", "--holder", "other")
            self.assertNotEqual(fresh["run_id"], lease)
            self.assertEqual(fresh["lease_expires_at"], original)
            self.assertLessEqual(datetime.fromisoformat(original) - datetime.fromisoformat(fresh["created_at"]),
                                 timedelta(hours=1))
            return
        edit = self.workspace / "first/a.txt"
        edit.parent.mkdir(exist_ok=True)
        edit.write_text("receipt")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", "first/a.txt")
        self.git("commit", "-qm", (
            f"Finish first file\n\nSpec-Kit-Feature: {directory}\nSpec-Kit-Unit: U01\n"
            f"Spec-Kit-Tasks: T001\nSpec-Kit-Run: {run.name}\nSpec-Kit-Step: git-commit-execute"
        ))
        self.env.pop("SPECKIT_TRIVIAL")
        receipt = self.git("rev-parse", "HEAD")
        if scenario == "on_time":
            result = speckit("complete", lease, "--sha", receipt)
            self.assertEqual(result["completed_sha"], receipt)
            self.assertEqual(speckit("task-states", repo, feature)["T001"]["status"], "completed")
            return
        with sqlite3.connect(database) as db:
            db.execute("UPDATE runs SET created_at=?,lease_expires_at=? WHERE run_id=?",
                       ("2026-01-01T10:00:00+00:00", "2026-01-01T12:00:00+00:00", lease))
        binding = run / "binding.json"
        binding.write_text(json.dumps(dict(terms, workflow_run_id=lease)))
        edit.write_text("pending")
        original = binding.read_bytes()
        self.assertIn("failed", speckit("complete", lease, "--sha", receipt, refused=True))
        self.assertNotEqual(self.flow("bind", run.name)[0].returncode, 0)
        self.assertEqual(binding.read_bytes(), original)
        self.assertEqual(edit.read_text(), "pending")
        expired = speckit("task-states", repo, feature)["T001"]
        self.assertEqual(expired["status"], "failed")
        self.assertEqual(expired["failed_run"]["run_id"], lease)
        with sqlite3.connect(database) as db:
            db.execute("UPDATE task_states SET status='open' WHERE repo=? AND feature=? AND task_id='T001'",
                       (repo, feature))
        self.assertNotIn(feature, [row["feature"] for row in speckit("ready", "--repo", repo)])
        speckit("load", str(path), "--repo", repo, "--sha", receipt)
        self.assertIn("failed", speckit("complete", lease, "--sha", receipt, refused=True))
        speckit("release", lease, refused=True)
        speckit(*bind, "--binding", binding.read_text(), refused=True)
        speckit(*bind, refused=True)
        speckit("bind", repo, feature, "U01", "--holder", "other", refused=True)
        status = speckit("status", "--repo", repo, "--feature", feature)[0]
        self.assertEqual((status["active_runs"], status["ready_units"], status["failed"]), ([], [], 1))
        failed = speckit("task-states", repo, feature)["T001"]
        self.assertEqual(failed["status"], expired["status"])
        self.assertEqual(failed["failed_run"], expired["failed_run"])
        self.assertEqual(failed["failed_run"]["binding"], json.loads(original))
        self.assertEqual(status["failed_runs"][0]["lease_expires_at"], "2026-01-01T12:00:00+00:00")
        self.assertEqual(binding.read_bytes(), original)
        self.assertEqual(edit.read_text(), "pending")
        with sqlite3.connect(database) as db:
            self.assertEqual(db.execute("SELECT run_id,stage,active,lease_expires_at FROM runs").fetchall(),
                             [(lease, "failed", 0, "2026-01-01T12:00:00+00:00")])
