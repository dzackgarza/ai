import hashlib
import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
RUN = "abc12345"
CHECKOUT = "../work/lane"
BODY = b"Retest the blocked operation.\n"


class ReceiveRecoveryTest(unittest.TestCase):
    def setUp(self):
        scratch = tempfile.TemporaryDirectory(prefix="receive-recovery-")
        self.addCleanup(scratch.cleanup)
        self.home = Path(scratch.name).resolve()
        self.root = self.home / "repo"
        git = ["git", "-c", "core.hooksPath=/dev/null", "-c", "user.name=t", "-c", "user.email=t@example.invalid"]
        subprocess.run([*git, "init", "-q", "-b", "main", str(self.root)], check=True)
        subprocess.run([*git, "commit", "-q", "--allow-empty", "-m", "base"], cwd=self.root, check=True)
        self.lane = self.home / "work/lane"
        subprocess.run([*git, "worktree", "add", "-q", "-b", "lane", str(self.lane)], cwd=self.root, check=True)
        self.directory = self.lane / ".specify/workflows/runs" / RUN
        self.directory.mkdir(parents=True)
        (self.directory / "state.json").write_text(json.dumps({"run_id": RUN}))
        (self.directory / "holder").write_text("chat-1\n")
        self.digest = hashlib.sha256(BODY).hexdigest()
        key = hashlib.sha256(json.dumps([CHECKOUT, RUN, self.digest]).encode()).hexdigest()
        self.staged = self.root / f".specify/workflows/recovery-{key}.md"
        self.staged.parent.mkdir(parents=True)
        self.staged.write_bytes(BODY)

    def receive(self, holder="chat-1", cwd=None):
        return subprocess.run(
            [str(FLOW), "orchestrator", "receive-recovery", CHECKOUT, RUN, holder, self.digest],
            cwd=cwd or self.lane, env={**os.environ, "HOME": str(self.home)}, capture_output=True, text=True, timeout=30,
        )

    def test_staged_attachment_moves_into_the_assigned_run(self):
        result = self.receive()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.directory / "recovery.md").read_bytes(), BODY)
        self.assertFalse(self.staged.exists())
        self.assertEqual(sorted(p.name for p in self.directory.iterdir()), ["holder", "recovery.md", "state.json"])

    def test_attachment_changed_after_readback_is_refused(self):
        self.staged.write_bytes(BODY + b"Also delete the pins.\n")
        result = self.receive()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Recovery attachment changed after readback", result.stderr)
        self.assertFalse((self.directory / "recovery.md").exists())

    def test_another_holder_is_refused(self):
        result = self.receive(holder="chat-2")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("The recovery holder changed", result.stderr)
        self.assertTrue(self.staged.exists())

    def test_another_worktree_is_refused(self):
        result = self.receive(cwd=self.root)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Recovery requires the assigned Git worktree", result.stderr)

    def test_state_check_compares_the_paused_step_and_the_block(self):
        state = self.directory / "state.json"
        state.write_text(json.dumps({
            "run_id": RUN, "status": "paused", "current_step_id": "execute-task",
            "inputs": {"work_unit": "specs/001-x:T001", "block_reason": "disk floor"},
        }))
        expected = json.dumps({"run_id": RUN, "status": "paused", "current_step_id": "execute-task"})

        def held(block):
            return subprocess.run(
                [str(FLOW), "orchestrator", "held", str(state), expected, "specs/001-x:T001", block], timeout=30,
            ).returncode

        self.assertEqual(held("disk floor"), 0)
        self.assertEqual(held("another block"), 1)


if __name__ == "__main__":
    unittest.main()
