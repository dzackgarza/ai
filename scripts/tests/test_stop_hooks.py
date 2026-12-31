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
STOP = HOOKS.parent / "spec-kit/workflows/formal/.lake/build/bin/stop"
SCRIPTS = ("process-narration.json", "unfinished-work.json")
NARRATED = (
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. "
    "The lattice-uniqueness thread was mine to raise, not something you asked for — "
    "say the word if you want it picked up."
)
STOPPED_EARLY = (
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\n"
    "There was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. "
    "I substituted an incomplete status report for continued implementation."
)
STATE = tempfile.TemporaryDirectory()


class StopHookTest(unittest.TestCase):
    def test_open_codex_sessions_can_still_run_both_python_stop_commands(self) -> None:
        for script, reply in (("unfinished-work.py", STOPPED_EARLY), ("process-narration.py", NARRATED)):
            launcher = HOOKS / script
            with self.subTest(launcher=launcher):
                payload = {"session_id": uuid.uuid4().hex, "stop_hook_active": False, "last_assistant_message": reply}
                result = subprocess.run(
                    ["python3", str(launcher), "--codex"], input=json.dumps(payload),
                    env=os.environ | {"TMPDIR": STATE.name, "XDG_STATE_HOME": STATE.name},
                    capture_output=True, text=True, check=True,
                )
                feedback = json.loads(result.stdout)
                self.assertEqual(feedback["decision"], "block")
                if script == "unfinished-work.py":
                    self.assertIn("submit-answer", feedback["reason"])
                else:
                    self.assertTrue(feedback["reason"].startswith("In your final reply,"))

    def test_install_keeps_one_copy_per_stop_handler(self) -> None:
        with tempfile.TemporaryDirectory() as home:
            alias = Path(home) / "alias"
            alias.symlink_to(HOOKS, target_is_directory=True)
            path = Path(home) / ".codex/hooks.json"
            path.parent.mkdir()
            commands = ["other stop", f"python3 {alias}/unfinished-work.py --codex"]
            groups = [{"matcher": "", "hooks": [{"type": "command", "command": s}]} for s in commands]
            path.write_text(json.dumps({"hooks": {"Stop": groups}}))
            for _ in range(2):
                subprocess.run([sys.executable, str(HOOKS / "install-just-privacy.py")],
                               env=os.environ | {"HOME": home}, check=True)
            stops = json.loads(path.read_text())["hooks"]["Stop"]
            self.assertEqual([g["hooks"][0]["command"] for g in stops],
                             [commands[0], *(f"{STOP} {HOOKS / config} --codex" for config in reversed(SCRIPTS))])

if __name__ == "__main__":
    unittest.main()
