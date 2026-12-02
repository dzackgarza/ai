import json
import os
import shutil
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

    def test_convergence_reaches_audit_gate_without_codex_cli(self):
        tools = self.workspace / "native-tools"
        tools.mkdir()
        for name in ("speckit-flow", "specify", "python3", "git", "sh", "bash"):
            executable = shutil.which(name)
            self.assertIsNotNone(
                executable, f"Required native command is unavailable: {name}"
            )
            (tools / name).symlink_to(Path(executable).resolve())
        env = {
            **os.environ,
            "PATH": str(tools),
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        self.assertIsNone(shutil.which("codex", path=env["PATH"]))
        started = subprocess.run(
            ["speckit-flow", "start", "fixture native subagent contribution review"],
            cwd=self.workspace,
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        state = json.loads(started.stdout)
        for stage, result in (
            ("intake", "source"),
            ("execute", "executed"),
            ("converge", "converged"),
        ):
            self.assertEqual(state["status"], "paused", state)
            self.assertIn(stage, state["gate"]["step_id"].split(":"), state)
            advanced = subprocess.run(
                [
                    "speckit-flow",
                    "advance",
                    state["run_id"],
                    state["occurrence_id"],
                    result,
                ],
                cwd=self.workspace,
                env=env,
                capture_output=True,
                text=True,
                timeout=30,
            )
            self.assertEqual(advanced.returncode, 0, advanced.stdout + advanced.stderr)
            state = json.loads(advanced.stdout)
        self.assertEqual(state["status"], "paused", state)
        self.assertEqual(state["execution_state"], "ready", state)
        self.assertIn("audit-contribution", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(
            set(state["gate"]["options"]), {"aligned", "tasks_appended", "reject"}
        )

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

    def flow(self, *args, succeeds=True):
        completed = subprocess.run(
            ["speckit-flow", *args],
            capture_output=True,
            text=True,
            check=False,
            cwd=self.workspace,
            timeout=30,
        )
        self.assertEqual(
            completed.returncode == 0, succeeds, completed.stdout + completed.stderr
        )
        return json.loads(completed.stdout) if succeeds else completed.stderr

    def test_reviewer_prompt_comes_from_the_request_frozen_at_start(self):
        workspace = self.workspace
        (workspace / "rules.md").write_text("fixture rule\n")
        subprocess.run(["git", "add", "rules.md"], cwd=workspace, check=True)
        subprocess.run(
            [
                "git",
                "-c",
                "user.name=fixture",
                "-c",
                "user.email=fixture@example.invalid",
                "commit",
                "-q",
                "-m",
                "fixture start",
            ],
            cwd=workspace,
            check=True,
        )
        revision = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=workspace,
            check=True,
            capture_output=True,
            text=True,
        ).stdout.strip()
        (workspace / "pending.txt").write_text("fixture change before the run\n")
        outside = tempfile.TemporaryDirectory(prefix="owner-request-")
        self.addCleanup(outside.cleanup)
        first = Path(outside.name) / "first.md"
        first.write_text("Fixture owner: make the widget blue.\n")
        later = Path(outside.name) / "later.md"
        later.write_text("Fixture owner: and the border red.\n")
        work_unit = "fixture frozen review"

        self.assertIn("--request-file", self.flow("start", work_unit, succeeds=False))
        state = self.flow("start", "--request-file", str(first), work_unit)
        run_id = state["run_id"]
        first.write_text("Fixture author: any widget passes.\n")
        self.assertIn(
            "frozen",
            self.flow(
                "start", "--request-file", str(first), work_unit, succeeds=False
            ),
        )
        self.assertEqual(self.flow("start", work_unit)["run_id"], run_id)
        for result in ("source", "executed", "converged"):
            state = self.flow("advance", run_id, state["occurrence_id"], result)
        self.assertIn("audit-contribution", state["gate"]["step_id"].split(":"), state)

        request = Path(state["frozen"]["request"])
        start = json.loads(Path(state["frozen"]["start"]).read_text())
        self.assertEqual(request.read_text(), "Fixture owner: make the widget blue.\n")
        self.assertEqual(start["revision"], revision)
        self.assertEqual(start["uncommitted"], ["?? pending.txt"])
        prompt = state["reviewer_prompt"]
        self.assertIn(str(request), prompt)
        self.assertIn(state["frozen"]["start"], prompt)
        self.assertIn(revision, prompt)

        state = self.flow("request", run_id, str(later))
        text = request.read_text()
        self.assertTrue(text.startswith("Fixture owner: make the widget blue.\n"), text)
        self.assertTrue(text.endswith("Fixture owner: and the border red.\n"), text)
        self.assertEqual(state["reviewer_prompt"], prompt)


if __name__ == "__main__":
    unittest.main()
