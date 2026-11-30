import json
import subprocess
import unittest


WORKSPACE = "/home/dzack/gitclones/openmath-status/.scratch/wt-retire-integrate-0834"


class OwnerWorkflowGateTest(unittest.TestCase):
    def test_native_start_and_next_return_the_retry_gate(self):
        completed = subprocess.run(
            ["speckit-flow", "start", "dzackgarza/research#827"],
            capture_output=True,
            text=True,
            check=False,
            cwd=WORKSPACE,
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
            cwd=WORKSPACE,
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
            cwd=WORKSPACE,
            timeout=30,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertEqual(json.loads(completed.stdout)["status"], "paused")


if __name__ == "__main__":
    unittest.main()
