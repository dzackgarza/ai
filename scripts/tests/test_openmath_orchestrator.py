import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class OpenMathOrchestratorTest(unittest.TestCase):
    def test_capacity_decides_the_lane_loop_and_a_cycle_takes_no_blocker(self):
        with tempfile.TemporaryDirectory(prefix="openmath-cycle-test-") as temp:
            home = Path(temp)
            shared = home / "ai"
            source = Path(__file__).resolve().parents[2]
            workspace = home / "project"
            (shared / "scripts").mkdir(parents=True)
            (shared / "spec-kit/workflows").mkdir(parents=True)
            runner = shared / "scripts/speckit-flow"
            for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
                shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
            shutil.copy2(source / "spec-kit/workflows/openmath-orchestrator.yml", shared / "spec-kit/workflows")
            (workspace / ".specify/memory").mkdir(parents=True)
            (workspace / ".specify/memory/constitution.md").write_text("Follow the approved task order.\n")
            (workspace / ".specify/integration.json").write_text(json.dumps({
                "version": "1.4.4", "integration_state_schema": 1,
                "installed_integrations": ["claude"],
                "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
                "integration": "claude", "default_integration": "claude",
            }))
            env = {
                **os.environ, "HOME": str(home), "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null",
                "SPECIFY_INIT_DIR": str(workspace),
            }

            def command(*args, ok=True):
                result = subprocess.run(list(map(str, args)), cwd=workspace, env=env, capture_output=True, text=True, timeout=60)
                if ok:
                    self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                return result

            def cycle(identity):
                return json.loads(command(runner, "start", "--workflow", "openmath-orchestrator", identity).stdout)

            def advance(state, result):
                return json.loads(command(runner, "advance", state["run_id"], state["occurrence_id"], result).stdout)

            command("git", "init", "-q", "-b", "main")

            low = cycle("cycle:low-disk")
            self.assertEqual(low["current_step_id"], "capacity", low)
            low = advance(low, "low_disk")
            self.assertEqual(low["current_step_id"], "reclaim", low)
            low = advance(low, "none")
            self.assertEqual(low["status"], "completed", low)
            record = json.loads((workspace / ".specify/workflows/runs" / low["run_id"] / "state.json").read_text())
            self.assertFalse([step for step in record["step_results"] if "select-lane" in step], record["step_results"].keys())

            full = advance(cycle("cycle:full"), "full")
            self.assertIn("select-lane", full["current_step_id"], full)
            refused = command(runner, "block", full["run_id"], full["occurrence_id"], "One lane failed.", ok=False)
            self.assertIn("A cycle has no blocker of its own", refused.stderr + refused.stdout)
            full = advance(full, "none_due")
            self.assertEqual(full["status"], "completed", full)


if __name__ == "__main__":
    unittest.main()
