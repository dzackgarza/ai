"""The gates of a review in a run: no session reviewer is started where the clerk has the work reviewed."""

import subprocess
import unittest

import test_task_bound_commits as fixture


class TestReviewGates(unittest.TestCase):
    def test_session_command_refuses_the_gates_of_the_clerk(self):
        project = fixture.TaskBoundCommitTest()
        self.addCleanup(project.doCleanups)
        project.setUp()
        unit = "specs/001-fixture"
        project.commission_for_feature(unit)
        result, state = project.flow("start", unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        self.assertNotIn("you_start_the_reviewer", state["review_gates"])
        gates = state["review_gates"]["the_clerk_has_it_reviewed"]["gates"]
        seen = set()
        for verdict in fixture.TO_EXECUTE:
            step = state["gate"]["step_id"]
            if step in gates:
                refused = subprocess.run(
                    ["speckit-flow", "reviewer", run], input="prompt", text=True,
                    cwd=project.workspace, env=project.env, capture_output=True, timeout=30
                )
                self.assertNotEqual(refused.returncode, 0)
                self.assertIn("not waiting for a session reviewer", refused.stderr)
                seen.add(step)
            result, state = project.flow("advance", run, state["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("analyze", seen)


if __name__ == "__main__":
    unittest.main()
