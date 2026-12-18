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
NARRATED = (
    "Yes. Dropping it.\n\nThe tensor interface work is committed and nothing is blocked. "
    "The lattice-uniqueness thread was mine to raise, not something you asked for — "
    "say the word if you want it picked up."
)
ANSWER = (
    "Yes. The rule makes the Study interface depend on a source that the specification never fixes. "
    "The spec names no screen, no client, and no revision. The layout, elements, wording, counts, and "
    "states of those screens are not written down. An acceptance criterion cannot compare the Study "
    "screen with a design that no document states."
)
STOPPED_EARLY = (
    "I stopped because I treated the end of my response as a valid work boundary. It was not.\n\n"
    "There was no blocker, ambiguity, or unsafe next action. The next architecture task was clear. "
    "I substituted an incomplete status report for continued implementation."
)
OPEN_ITEMS = (
    "Open items, after the work I could do:\n\n"
    "- **Privacy-gate change:** commit `028a9f93` on local branch `worktree-privacy-gate-upstream-merges` "
    "is not pushed. The push was denied to me because it widens the accepted list of a guard."
)
MID_WORK = (
    "The live test passes. Adding the pure keyword test, then checking the existing `next` tests, "
    "which replace the DAG with a fixture and would now reach live GitHub for the PR query:"
)
LEFT_UNTRACKED = (
    "The exporter README points to it. Both documentation changes are on main. "
    "The inventory itself remains local and untracked."
)
WORK_REPORTS = (
    "Complete. The table uses the new notation and the commit is on main. Nothing outstanding.",
    "The rule already exists. My first answer missed it because I treated the question as a request for more explanation.",
    "Everything you approved is done: the spec 003 corrections are on `origin/main` at `f4744b5f` "
    "(fast-forward from `6f675128`, seven commits), and Spec Kit run `3e3bb6eb` is completed as delivered.",
)
USER_ACTION_REPORT = (
    "I added the sync status, but the page at http://127.0.0.1:8780/ is broken until you reinstall the app. "
    "It now serves the new interface, while the installed app still runs the older service code that doesn't "
    "send the sync times, so the page throws an error.\n\n"
    "The new service test passes, and so does the new interface test of the failed state, with screenshots "
    "checked at 1440 and 500 px wide.\n\n"
    "The hook stops me from running the private `install` recipe, so please type `! just install`."
)
USER_ACTION_FINAL = (
    "Type `! just install` to install the app with the new service. "
    "Until then, the page at http://127.0.0.1:8780/ shows an error."
)
PENDING_CHECK = (
    "Neither item has moved yet. The fix is live on the host. The next check, which is mine, "
    "is whether a cycle on the new rules hands the held run its step."
)
REPLIES = {"process-narration.py": NARRATED, "unfinished-work.py": STOPPED_EARLY}
STATE = tempfile.TemporaryDirectory()


def hook_output(script: str, session: str, stop_hook_active: bool, reply: str) -> str:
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
                output = json.loads(hook_output(script, uuid.uuid4().hex, stop_hook_active=False, reply=REPLIES[script]))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_turn_already_continued_by_a_stop_hook_ends(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                self.assertEqual(hook_output(script, uuid.uuid4().hex, stop_hook_active=True, reply=REPLIES[script]), "")

    def test_reply_that_repeats_the_matched_reply_gets_the_repeat_prompt(self) -> None:
        rules = json.loads((HOOKS / "process-narration.json").read_text(encoding="utf-8"))
        session = uuid.uuid4().hex
        hook_output("unfinished-work.py", session, stop_hook_active=False, reply=STOPPED_EARLY)
        printed = hook_output("process-narration.py", session, stop_hook_active=True, reply=STOPPED_EARLY)
        self.assertNotEqual(printed, "")
        self.assertEqual(json.loads(printed)["hookSpecificOutput"]["additionalContext"], rules["repeat_prompt"])
        self.assertEqual(hook_output("process-narration.py", session, stop_hook_active=True, reply=STOPPED_EARLY), "")

    def test_final_reply_that_restates_the_users_action_ends_the_turn(self) -> None:
        session = uuid.uuid4().hex
        hook_output("process-narration.py", session, stop_hook_active=False, reply=USER_ACTION_REPORT)
        self.assertEqual(hook_output("process-narration.py", session, stop_hook_active=True, reply=USER_ACTION_FINAL), "")

    def test_answer_about_what_a_document_lacks_ends_the_turn(self) -> None:
        for script in SCRIPTS:
            with self.subTest(script=script):
                self.assertEqual(hook_output(script, uuid.uuid4().hex, stop_hook_active=False, reply=ANSWER), "")

    def test_tagged_answer_ends_the_turn(self) -> None:
        for script in SCRIPTS:
            for tag in ("[answer]", "[math]", "[answer] [math]"):
                with self.subTest(script=script, tag=tag):
                    reply = f"{REPLIES[script]}\n\n{tag}"
                    self.assertEqual(hook_output(script, uuid.uuid4().hex, stop_hook_active=False, reply=reply), "")

    def test_reply_with_open_work_gets_the_unfinished_work_prompt(self) -> None:
        for reply in (OPEN_ITEMS, MID_WORK, LEFT_UNTRACKED, PENDING_CHECK):
            with self.subTest(reply=reply):
                output = json.loads(hook_output("unfinished-work.py", uuid.uuid4().hex, stop_hook_active=False, reply=reply))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_work_report_gets_the_narration_prompt(self) -> None:
        for reply in WORK_REPORTS:
            with self.subTest(reply=reply):
                output = json.loads(hook_output("process-narration.py", uuid.uuid4().hex, stop_hook_active=False, reply=reply))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_reply_that_says_the_agent_stopped_gets_the_unfinished_work_prompt(self) -> None:
        output = json.loads(hook_output("unfinished-work.py", uuid.uuid4().hex, stop_hook_active=False, reply=STOPPED_EARLY))
        self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_new_reply_after_the_prompt_ends_the_turn(self) -> None:
        for reply in ("Done.", "The lattice has rank 3 and discriminant 8."):
            with self.subTest(reply=reply):
                session = uuid.uuid4().hex
                hook_output("process-narration.py", session, stop_hook_active=False, reply=NARRATED)
                self.assertEqual(hook_output("process-narration.py", session, stop_hook_active=True, reply=reply), "")


if __name__ == "__main__":
    unittest.main()
