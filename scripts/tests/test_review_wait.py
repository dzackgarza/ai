"""The gates of a review in a run: the command of the author waits for the queue of the clerk."""

import json
import subprocess
import unittest

import clerk_fixture
import test_task_bound_commits as fixture


class TestReviewWait(unittest.TestCase):
    def test_the_command_of_the_author_waits_for_the_queue_and_prints_both_verdicts(self):
        project = fixture.TaskBoundCommitTest()
        self.addCleanup(project.doCleanups)
        project.setUp()
        unit = "specs/001-fixture"
        project.commission_for_feature(unit)
        result, state = project.flow("start", unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        rule = state["review_gates"]["the_clerk_has_it_reviewed"]["rule"]
        gates = state["review_gates"]["the_clerk_has_it_reviewed"]["gates"]
        for part in ("review-queue", "reads each filed request by itself", f"speckit-flow next {run}"):
            self.assertIn(part, rule)
        self.assertNotIn("agent-reviewer", rule)
        for verdict in fixture.TO_EXECUTE:
            if state["gate"]["step_id"] in gates:
                break
            result, state = project.flow("advance", run, state["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(rule, state["reviewer"])

        reviewer = project.register / "reviewer"
        reads = reviewer.read_text()
        reviewer.write_text("#!/bin/sh\n")
        clerk_fixture.prepare(project.register, project.workspace, run, text=clerk_fixture.DESIGN)
        settings = {**project.env, "CLERK_FIXTURE": str(project.register)}
        waits = subprocess.Popen([clerk_fixture.BINARY, "speckit", "review", run], cwd=project.workspace, text=True,
                                 env=settings, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.addCleanup(waits.kill)
        self.assertIn("Request 1 is filed", waits.stderr.readline())
        failed = clerk_fixture.file(project.register, "reviewer", "review", {"request": 1, "unfinished": "No quota."})
        self.assertEqual(failed.returncode, 0, failed.stderr)
        self.assertIn("No quota. The queue repeats it.", waits.stderr.readline())
        self.assertIsNone(waits.poll())
        reviewer.write_text(reads)
        subprocess.run([reviewer, "1"], check=True, env=settings, capture_output=True)
        printed, problem = waits.communicate(timeout=20)
        self.assertEqual(waits.returncode, 0, problem)
        self.assertEqual(json.loads(printed)["request"], 1)


if __name__ == "__main__":
    unittest.main()
