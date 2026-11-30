import json
import subprocess
import unittest


WORKSPACE = "/home/dzack/gitclones/openmath-status/.scratch/wt-retire-integrate-0834"


class OwnerWorkflowGateTest(unittest.TestCase):
    def test_native_start_accepts_the_shared_workflow(self):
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
        gate = json.loads(continued.stdout)["gate"]
        self.assertIn("abort", gate["options"])


if __name__ == "__main__":
    unittest.main()
