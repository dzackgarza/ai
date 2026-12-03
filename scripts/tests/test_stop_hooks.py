from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import unittest
import uuid
from pathlib import Path

HOOKS = Path(__file__).resolve().parents[2] / "hooks"
SCRIPTS = ("process-narration.py", "unfinished-work.py")
REPEAT = "The tests passed when I ran them. The push failed and is not done yet."
REPORT = "I ran the tests and they passed. The push failed and is not done."
STATE = tempfile.TemporaryDirectory()


def hook_output(script: str, session: str, stop_hook_active: bool, reply: str = REPORT) -> str:
    payload = {"session_id": session, "stop_hook_active": stop_hook_active, "last_assistant_message": reply}
    result = subprocess.run(
        [sys.executable, str(HOOKS / script)],
        input=json.dumps(payload),
        env=os.environ | {"TMPDIR": STATE.name},
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout


class StopHookTest(unittest.TestCase):
    def test_first_stop_of_a_turn_gets_the_prompt(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                output = json.loads(hook_output(script, uuid.uuid4().hex, stop_hook_active=False))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_turn_already_continued_by_a_stop_hook_ends(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                self.assertEqual(hook_output(script, uuid.uuid4().hex, stop_hook_active=True), "")

    def test_reply_that_repeats_the_matched_reply_gets_the_repeat_prompt(self) -> None:
        rules = json.loads((HOOKS / "process-narration.json").read_text(encoding="utf-8"))
        session = uuid.uuid4().hex
        hook_output("unfinished-work.py", session, stop_hook_active=False)
        printed = hook_output("process-narration.py", session, stop_hook_active=True, reply=REPEAT)
        self.assertNotEqual(printed, "")
        self.assertEqual(json.loads(printed)["hookSpecificOutput"]["additionalContext"], rules["repeat_prompt"])
        self.assertEqual(hook_output("process-narration.py", session, stop_hook_active=True, reply=REPEAT), "")

    def test_new_reply_after_the_prompt_ends_the_turn(self) -> None:
        for reply in ("Done.", "The lattice has rank 3 and discriminant 8."):
            with self.subTest(reply=reply):
                session = uuid.uuid4().hex
                hook_output("process-narration.py", session, stop_hook_active=False)
                self.assertEqual(hook_output("process-narration.py", session, stop_hook_active=True, reply=reply), "")


if __name__ == "__main__":
    unittest.main()
