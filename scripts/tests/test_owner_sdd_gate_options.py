import json
import subprocess
import unittest
import tempfile
from pathlib import Path


class OwnerWorkflowGateTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="owner-sdd-gate-test-")
        self.addCleanup(temp.cleanup)
        workspace = Path(temp.name)
        subprocess.run(["git", "init", "-q", str(workspace)], check=True)
        spec = workspace / ".specify"
        spec.mkdir()
        (spec / "integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        self.workspace = workspace

    def test_author_cannot_supply_the_independent_review_verdict(self):
        started = subprocess.run(
            ["speckit-flow", "start", "fixture independent contribution review"],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stderr)
        run_id = json.loads(started.stdout)["run_id"]
        completed = subprocess.run(
            [
                "specify",
                "workflow",
                "resume",
                run_id,
                "--input",
                "intake_result=source",
                "--input",
                "execute_result=executed",
                "--input",
                "converge_result=converged",
                "--input",
                "audit_contribution_result=aligned",
                "--input",
                "deliver_result=delivered",
                "--json",
            ],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertNotEqual(completed.returncode, 0, completed.stdout)
        inspected = subprocess.run(
            ["speckit-flow", "next", run_id],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(inspected.returncode, 0, inspected.stderr)
        self.assertNotEqual(json.loads(inspected.stdout)["status"], "completed")

    def test_legacy_run_cannot_capture_a_post_implementation_baseline(self):
        workflow = self.workspace / "legacy.yml"
        workflow.write_text(
            json.dumps(
                {
                    "schema_version": "1.0",
                    "workflow": {
                        "id": "owner-sdd",
                        "name": "Legacy owner workflow",
                        "version": "2.4.0",
                    },
                    "inputs": {
                        "work_unit": {"type": "string", "required": True},
                        "intake_result": {"type": "string", "default": ""},
                    },
                    "steps": [
                        {
                            "id": "intake",
                            "type": "gate",
                            "verdict_input": "intake_result",
                            "message": "Classify the existing work unit.",
                            "options": ["source", "reject"],
                            "on_reject": "retry",
                        }
                    ],
                }
            )
        )
        started = subprocess.run(
            [
                "specify",
                "workflow",
                "run",
                str(workflow),
                "--input",
                "work_unit=fixture legacy baseline",
                "--json",
            ],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        run_id = json.loads(started.stdout)["run_id"]
        (self.workspace / "contribution.txt").write_text(
            "change after the run started\n"
        )
        captured = subprocess.run(
            ["speckit-flow", "_baseline", run_id],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertNotEqual(captured.returncode, 0, captured.stdout)
        reference = subprocess.run(
            [
                "git",
                "show-ref",
                "--verify",
                "--quiet",
                f"refs/speckit/{run_id}/baseline",
            ],
            cwd=self.workspace,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(reference.returncode, 1, reference.stdout + reference.stderr)

    def test_native_start_and_next_return_the_retry_gate(self):
        workspace = self.workspace
        completed = subprocess.run(
            ["speckit-flow", "start", "fixture/project#827"],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        state = json.loads(completed.stdout)
        self.assertIsInstance(state["run_id"], str)
        self.assertEqual(state["status"], "paused")
        continued = subprocess.run(
            ["speckit-flow", "next", str(state["run_id"])],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(continued.returncode, 0, continued.stderr)
        current = json.loads(continued.stdout)
        self.assertIn("reject", current["gate"]["options"])
        completed = subprocess.run(
            [
                "speckit-flow",
                "advance",
                state["run_id"],
                current["occurrence_id"],
                "reject",
            ],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertEqual(json.loads(completed.stdout)["status"], "paused")


if __name__ == "__main__":
    unittest.main()
