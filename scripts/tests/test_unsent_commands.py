"""A command that was refused before it ran sent nothing, and a task for one kind of agent is a stated wait."""
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_openmath_ordered_actions import FLOW, PROJECT, fleet, operations

COMMAND = {"repository": PROJECT, "kind": "send", "command": "true", "ref": {"session": "a"}, "chat": "a"}
OUTCOMES = {"3": "skipped", "75": "refused", "1": "unconfirmed", "125": "unconfirmed"}


class UnsentCommandsTest(unittest.TestCase):
    def setUp(self):
        self.runs = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.run = self.cycle("earlier")

    def cycle(self, name):
        run = self.runs / name
        (run / "receipts").mkdir(parents=True)
        (run / "plan.json").write_text(json.dumps(
            {"decisions": {"one": COMMAND}, "commands": [{"id": "one", "command": "true"}], "work": []}))
        return run

    def flow(self, action, run, *rest):
        return subprocess.run([str(FLOW), "orchestrator", action, str(run), *rest], capture_output=True, text=True)

    def ended(self, status):
        receipt = self.run / "receipts/one.json.exit"
        receipt.write_text(status + "\n")

    def test_a_status_names_whether_the_message_went_out(self):
        later = self.cycle("later")
        for status, outcome in OUTCOMES.items():
            self.ended(status)
            done = self.flow("command-receipts", self.run)
            self.assertEqual(done.returncode, 0, done.stderr)
            self.assertEqual(json.loads(done.stdout)["failed"][0]["outcome"], outcome)
            waiting = json.loads(self.flow("pending", later).stdout)
            self.assertEqual(PROJECT in waiting, outcome == "unconfirmed", (status, waiting))

    def test_the_check_before_a_command_has_its_own_status(self):
        (self.run / "facts.json").write_text(json.dumps(fleet(PROJECT)))
        self.assertEqual(self.flow("check-effect", self.run, "one").returncode, 75)

    def test_a_task_for_a_frontier_agent_is_a_stated_wait(self):
        observed = fleet(PROJECT)
        observed["lanes"] = []
        reason = "specs/001-example:T001 is planned for a frontier agent."
        repository = observed["repositories"][PROJECT]
        repository.update(issue=None, held=False, head={}, reason=reason, agent="frontier")
        decision = operations(observed)[f"repository:{PROJECT}"]
        self.assertEqual(decision["wait"], {"kind": "agent", "evidence": reason})
        repository.update(agent=None)
        self.assertEqual(operations(observed), {})


if __name__ == "__main__":
    unittest.main()
