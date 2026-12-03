from __future__ import annotations

import json
import subprocess
import sys
import unittest
from pathlib import Path

HOOKS = Path(__file__).resolve().parents[2] / "hooks"
SCRIPTS = ("process-narration.py", "unfinished-work.py")
REPORT = "I ran the tests and they passed. The push failed and is not done."


def hook_output(script: str, stop_hook_active: bool) -> str:
    payload = {"stop_hook_active": stop_hook_active, "last_assistant_message": REPORT}
    result = subprocess.run(
        [sys.executable, str(HOOKS / script)],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout


class StopHookTest(unittest.TestCase):
    def test_first_stop_of_a_turn_gets_the_prompt(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                output = json.loads(hook_output(script, stop_hook_active=False))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_turn_already_continued_by_a_stop_hook_ends(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                self.assertEqual(hook_output(script, stop_hook_active=True), "")


if __name__ == "__main__":
    unittest.main()
