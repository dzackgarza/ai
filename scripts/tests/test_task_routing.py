import json
import subprocess
import unittest
from pathlib import Path

import test_owner_sdd_gate_options as gate_options
from intake_fixture import observations


REPOSITORY = Path(__file__).resolve().parents[2]


class TaskRoutingTest(unittest.TestCase):
    def test_planning_intake_cannot_authorize_implementation(self):
        fixture = gate_options.OwnerWorkflowGateTest()
        self.addCleanup(fixture.doCleanups)
        fixture.setUp()
        identity = "prepare a fixture plan"
        fixture.commission(identity, "owner-sdd")
        result, state = fixture.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        record = fixture.workspace / ".specify/workflows/runs" / run / "intake.json"

        def advance(route):
            return subprocess.run(
                [REPOSITORY / "scripts/speckit-flow", "advance", run, state["occurrence_id"], route],
                cwd=fixture.workspace, capture_output=True, text=True, timeout=30,
            )

        record.write_text(json.dumps({
            **observations("source"), "authorization": "planning", "specification": "missing", "plan": "stale",
        }))
        self.assertIn("select feature, not tasks", advance("tasks").stderr)
        record.write_text(json.dumps({**observations("source"), "authorization": "planning", "plan": "stale"}))
        self.assertIn("select plan, not tasks", advance("tasks").stderr)
        record.write_text(json.dumps({**observations("feature"), "authorization": "planning"}))
        feature = advance("feature")
        self.assertEqual(feature.returncode, 0, feature.stderr)
        gate = json.loads(feature.stdout)
        self.assertEqual(gate["current_step_id"], "authorization")
        authorize = ("advance", run, gate["occurrence_id"])
        refused, _ = fixture.flow(*authorize, "implement")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("plan_only", refused.stderr)
        accepted, _ = fixture.flow(*authorize, "plan_only")
        self.assertEqual(accepted.returncode, 0, accepted.stderr)


if __name__ == "__main__":
    unittest.main()
