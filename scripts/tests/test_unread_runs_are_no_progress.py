"""A cycle advanced only when two readings of the runs of one project differ. Runs the built program, no agent."""
import json
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from test_cycle_accounting import PROJECT, fleet, only_decisions, operations
from test_openmath_ordered_actions import FLOW


def lane(project, updated="2026-12-01T00:00:00+00:00"):
    return {project: {"lanes": {".": [{
        "run_id": "one", "state": "blocked", "updated": updated, "work_unit": "a:T001"}]}}}


def unread(project):
    return {project: {"lanes": None}}


class UnreadRunsTest(unittest.TestCase):
    def setUp(self):
        with patch("subprocess.Popen", side_effect=only_decisions):
            self.facts = fleet(PROJECT, "fixture/two")
            self.decisions = operations(self.facts)
        wait = {"kind": "dependency", "operation": "read input", "evidence": "missing"}
        returned = {row["run_id"]: {**row, "wait": wait}
                    for row in self.facts["lanes"] if self.decisions[row["key"]]["kind"] == "recover"}
        self.steps = {"check-returns": {"status": "completed", "output": {"data": returned}}}

    def account(self, *snapshots):
        """The account of the last of these cycles, each of which returned nothing but waits."""
        with tempfile.TemporaryDirectory() as directory:
            for index, snapshot in enumerate(snapshots):
                run = Path(directory) / f"0000000{index}"
                run.mkdir()
                (run / "openmath-lanes.json").write_text(json.dumps(snapshot))
                (run / "state.json").write_text(json.dumps({
                    "run_id": run.name, "workflow_id": "openmath-orchestrator",
                    "status": "completed" if index + 1 < len(snapshots) else "running",
                    "created_at": f"2026-12-20T0{index}:00:00+00:00",
                    "updated_at": f"2026-12-20T0{index}:00:00+00:00", "step_results": self.steps}))
            (run / "plan.json").write_text(json.dumps({"decisions": self.decisions}))
            (run / "facts.json").write_text(json.dumps(self.facts))
            return subprocess.run([str(FLOW), "account-cycle", run], capture_output=True, text=True)

    def stalls(self, *snapshots):
        done = self.account(*snapshots)
        self.assertEqual(done.returncode, 1, done.stdout + done.stderr)
        self.assertIn("Stalled cycle", done.stderr)

    def test_a_project_that_one_reading_lacks_is_no_change(self):
        both = {**lane("o/p"), **lane("o/q")}
        self.stalls(both, {**lane("o/p"), **unread("o/q")})
        self.stalls({**lane("o/p"), **unread("o/q")}, both)

    def test_a_first_cycle_has_no_earlier_reading(self):
        self.stalls(lane("o/p"))

    def test_a_run_that_moved_is_a_change(self):
        done = self.account({**lane("o/p"), **unread("o/q")},
                            {**lane("o/p", "2026-12-20T00:30:00+00:00"), **lane("o/q")})
        self.assertEqual(done.returncode, 0, done.stderr)


if __name__ == "__main__":
    unittest.main()
