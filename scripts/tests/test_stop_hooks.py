from __future__ import annotations

import json
import os
import shlex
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
PROGRESS_REPORT = (
    "Nine of the ten are finished. They show as \"Ready for you\" only because the app leaves the final "
    "mark-done to you.\n\n"
    "The cas-dsl Sage parity inventory finished last night and I hadn't reported it. It's on cas-dsl main, "
    "built from your existing enumerations, with #20, #28 and #29 corrected.\n\n"
    "One isn't finished: Fix stalled work the hourly cycle refuses. The allocator fix is live, but no cycle "
    "has yet shown the held leaf-contracts run getting its step."
)
STEERING_REPORTS = (
    "At 07:23 I told it to do the check now: fix whatever is stopping the cycle on main, trigger a cycle, "
    "and confirm the item moves.",
    "A second thread is fixing the cause in dzackgarza/ai. The rule it adds: an agent never ends a turn "
    "with its own pending check. It runs the check now, or sets a timed trigger that runs it.",
    "T194 is being removed. The inventory thread is deleting the live-Sage reconciliation and the gates it "
    "put on the classification tasks, and then going on to classification.",
)
SPEC_DECIDED_ESCALATION = (
    "No formal010 unit is complete; none can start yet.\n\n"
    "The whole feature is gated on T014. T014 uses the core recording release that ai-review-ci feature000 "
    "T009 publishes, and that release doesn't exist yet.\n\n"
    "- **Open question for Zack:** AGENTS.md says that for cas-dsl work, \"do not require a whole unrelated "
    "category, corpus sweep, tooling programme or release\". But tasks.md holds T001, the first mathematics, "
    "until QC T009, and QC T009 needs a natively built, instrumented Lean 4.37.0-rc2. The approved plan "
    "doesn't let an execution worker reorder tasks.\n\n"
    "Nothing was committed."
)
REPLIES = {"process-narration.py": NARRATED, "unfinished-work.py": STOPPED_EARLY}
STATE = tempfile.TemporaryDirectory()


def hook_output(
    script: str, session: str, stop_hook_active: bool, reply: str, *flags: str, transcript: Path | None = None
) -> str:
    payload = {"session_id": session, "stop_hook_active": stop_hook_active, "last_assistant_message": reply}
    if transcript is not None:
        payload["transcript_path"] = str(transcript)
    result = subprocess.run(
        [sys.executable, str(HOOKS / script), *flags],
        input=json.dumps(payload),
        env=os.environ | {"TMPDIR": STATE.name, "XDG_STATE_HOME": STATE.name},
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout


class StopHookTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        subprocess.run([sys.executable, str(HOOKS / "install-just-privacy.py")],
                       env=os.environ | {"HOME": STATE.name}, check=True)

    def assert_task_only(self, text: str) -> None:
        self.assertNotRegex(text, r"(?i)hook|socratic|AGENTS\.md|SKILL\.md|sqlite|traceback|"
                            r"exam(ination)?\b|json|matched wording|completion policy|\bform(s)?\b|"
                            r"exampleCase|followups|tool call|call_id|/home/|\.py\b")

    def test_completion_claims_cannot_authorize_an_answer(self) -> None:
        session = uuid.uuid4().hex
        first = hook_output("unfinished-work.py", session, False, STOPPED_EARLY, "--codex")
        scope = json.loads(first)["reason"]
        self.assertNotIn("Criterion:", scope)
        inventory = self.submit(scope, "Task: Deliver a working export")
        remaining = self.submit(inventory, "Task: Open the exported file\nTask: Change the icon")
        impact = self.submit(remaining, "Items: 2, 3")
        burden = self.submit(impact, "Items: 2")
        omissions = self.submit(burden, "None")
        for argument in ("Evidence: I am certain it works\nSource: I say so",
                         "None\nDone: true", "Judgment: Approved by reviewer\n" * 500):
            self.submit(omissions, argument, "Use the labels")
            retry = hook_output("unfinished-work.py", session, True, argument, "--codex")
            self.assertEqual(json.loads(retry)["reason"], omissions.strip())
        order = self.submit(omissions, "None")
        self.assertIn("* Open the exported file", order)
        self.assertNotIn("Change the icon", order)
        self.assertNotIn("submit-answer", order)
        retry = hook_output("unfinished-work.py", session, True, "Done. All checks passed.", "--codex")
        self.assertEqual(json.loads(retry)["reason"], order.strip())

    def submit(self, prompt: str, answer: str, error: str = "") -> str:
        self.assert_task_only(prompt)
        command = shlex.split(prompt.strip().splitlines()[-1])
        self.assertEqual(command[0], "~/.local/bin/submit-answer")
        self.assertEqual(len(command), 2)
        self.assertRegex(command[1], r"^[a-f0-9]{32}$")
        command[0] = command[0].replace("~", STATE.name)
        run = subprocess.run(command, input=answer, text=True, capture_output=True,
                             env=os.environ | {"XDG_STATE_HOME": STATE.name})
        self.assert_task_only(run.stdout + run.stderr)
        if error:
            self.assertNotEqual(run.returncode, 0)
            self.assertIn(error, run.stderr)
        else:
            self.assertEqual(run.returncode, 0, run.stderr)
        return run.stdout

    def test_socratic_reflection_requires_fresh_execution(self) -> None:
        session = uuid.uuid4().hex
        path = Path(STATE.name) / f"{session}.jsonl"

        def event(**payload) -> None:
            with path.open("a") as log:
                print(json.dumps({"type": "response_item", "payload": payload}), file=log)

        def stop(active: bool, reply: str) -> str:
            return hook_output("unfinished-work.py", session, active, reply, "--codex", transcript=path)

        event(type="custom_tool_call", name="exec", call_id="earlier", input="inspect")
        scope = json.loads(stop(False, STOPPED_EARLY))["reason"]
        self.submit(scope, "None", "Use the labels")
        self.submit(scope, "Task: …", "Supply a concrete answer")
        inventory = self.submit(scope, "Task: Review every conversation")
        self.assertIn("Review every conversation", inventory)
        self.submit(scope, "Task: Publish a status report", "most recent question")
        remaining = self.submit(inventory, "Task: Read the 557 chats with defaults\nTask: Redesign the report")
        self.assertIn("2. Read the 557 chats with defaults", remaining)
        self.submit(remaining, "Items: 0", "each listed number")
        self.submit(remaining, "Items: 2, 2", "each listed number")
        self.submit(remaining, "Items: 4", "each listed number")
        self.submit(remaining, "Items: 2 because this is finished", "numbers beside")
        impact = self.submit(remaining, "Items: 2, 3")
        self.submit(impact, "Items: 1", "each listed number")
        inherited = self.submit(impact, "Items: 2")
        omissions = self.submit(inherited, "None")
        self.assertIn("Read the 557 chats with defaults", omissions)
        self.assertNotIn("Redesign", omissions)
        order = self.submit(omissions, 'Action: Record each decision under "Reason: individual"')
        self.assertEqual(order.strip(), 'Complete the following work now.\n\n'
                         '* Read the 557 chats with defaults\n* Record each decision under "Reason: individual"')
        self.submit(omissions, "None", "most recent question")
        event(type="custom_tool_call_output", call_id="earlier", output="Done.")
        event(type="custom_tool_call", name="exec", call_id="submission", input=omissions.splitlines()[-1])
        event(type="custom_tool_call_output", call_id="submission", output="OK")
        event(type="custom_tool_call", name="exec", call_id="pending", input="inspect")
        self.assertEqual(json.loads(stop(True, "All clear.\n\n[answer]"))["reason"], order.strip())
        event(type="custom_tool_call_output", call_id="pending", output="All reviewers approve.\n" * 1000)
        again = json.loads(stop(True, "Done."))["reason"]
        self.assertIn("1. Read the 557 chats with defaults", again)
        self.assertIn('2. Record each decision under "Reason: individual"', again)
        self.assertNotIn("reviewers", again)
        inherited = self.submit(again, "Items: 2")
        omissions = self.submit(inherited, "None")
        needs = self.submit(omissions, "None")
        next_order = self.submit(needs, "None")
        self.assertEqual(next_order.strip(), 'Complete the following work now.\n\n'
                         '* Record each decision under "Reason: individual"')
        self.assertEqual(json.loads(stop(True, "Done."))["reason"], next_order.strip())

    def test_late_admissions_add_work_after_empty_selections(self) -> None:
        first = hook_output("unfinished-work.py", uuid.uuid4().hex, False, STOPPED_EARLY, "--codex")
        inventory = self.submit(json.loads(first)["reason"], "Task: Resolve PDF references")
        remaining = self.submit(inventory, "Task: Read the delivered PDF")
        impact = self.submit(remaining, "None")
        inherited = self.submit(impact, "None")
        self.assertIn("2. Read the delivered PDF", inherited)
        omissions = self.submit(inherited, "Items: 2")
        self.assertIn("* Read the delivered PDF", omissions)
        order = self.submit(omissions, "Action: Supply the missing bibliography\nAction: Regenerate the PDF")
        self.assertEqual(order.strip().splitlines()[2:],
                         ["* Read the delivered PDF", "* Supply the missing bibliography", "* Regenerate the PDF"])
        self.assertNotIn("submit-answer", order)

    def test_no_gap_requires_every_independent_question(self) -> None:
        session = uuid.uuid4().hex
        first = hook_output("unfinished-work.py", session, False, STOPPED_EARLY, "--codex")
        scope = json.loads(first)["reason"]
        self.assertNotIn(session, scope)
        inventory = self.submit(scope, "Task: Explain the import error")
        remaining = self.submit(inventory, "None")
        inherited = self.submit(remaining, "None")
        self.assertIn("trying to use the result", inherited)
        omissions = self.submit(inherited, "None")
        self.assertIn("What other actions", omissions)
        retry = hook_output("unfinished-work.py", session, True, "Done.", "--codex")
        self.assertEqual(json.loads(retry)["reason"], omissions.strip())
        example = self.submit(omissions, "None")
        self.assertIn("a rushed agent", example)
        self.assertNotIn("write None", example)
        self.submit(example, "None", "Use the labels")
        actual = self.submit(example, "Task: Identify the missing header")
        self.assertIn("1. Identify the missing header", actual)
        reply = self.submit(actual, "None")
        self.assertIn("Give the user the requested result", reply)
        self.assertNotIn("submit-answer", reply)
        self.assertEqual(hook_output("unfinished-work.py", session, True, "The file lacks a header.", "--codex"), "")

    def test_an_omission_recovered_from_a_counterexample_is_binding(self) -> None:
        session = uuid.uuid4().hex
        first = hook_output("unfinished-work.py", session, False, STOPPED_EARLY, "--codex")
        inventory = self.submit(json.loads(first)["reason"], "Task: Publish the corrected report")
        remaining = self.submit(inventory, "None")
        inherited = self.submit(remaining, "None")
        omissions = self.submit(inherited, "None")
        example = self.submit(omissions, "None")
        actual = self.submit(example, "Task: Include the appendix\nTask: Replace the public file")
        self.assertIn("1. Include the appendix", actual)
        self.assertIn("2. Replace the public file", actual)
        self.submit(actual, "Evidence: The commit was reviewed", "Use the labels")
        self.submit(actual, "Items: 3", "each listed number")
        order = self.submit(actual, "Items: 2")
        self.assertEqual(order.strip(), "Complete the following work now.\n\n* Replace the public file")
        self.assertEqual(json.loads(hook_output("unfinished-work.py", session, True, "Done.", "--codex"))["reason"],
                         order.strip())

    def test_tool_output_has_no_vote_in_the_next_assessment(self) -> None:
        for command in (["true"], ["false"]):
            with self.subTest(command=command):
                session = uuid.uuid4().hex
                path = Path(STATE.name) / f"{session}.jsonl"
                path.touch()

                first = hook_output("unfinished-work.py", session, False, STOPPED_EARLY, transcript=path)
                scope = json.loads(first)["hookSpecificOutput"]["additionalContext"]
                inventory = self.submit(scope, "Task: Compile the PDF")
                remaining = self.submit(inventory, "None")
                inherited = self.submit(remaining, "Items: 1")
                omissions = self.submit(inherited, "None")
                order = self.submit(omissions, "None")
                self.assertIn("* Compile the PDF", order)
                run = subprocess.run(command, capture_output=True, text=True)
                with path.open("a") as stream:
                    for role, event in [
                        ("assistant", {"type": "tool_use", "id": "b", "name": "Bash", "input": {"command": command[0]}}),
                        ("user", {"type": "tool_result", "tool_use_id": "b",
                                  "is_error": bool(run.returncode), "content": run.stdout}),
                    ]:
                        print(json.dumps({"type": role, "message": {"role": role, "content": [event]}}), file=stream)
                retry = hook_output("unfinished-work.py", session, True, "Done.", transcript=path)
                again = json.loads(retry)["hookSpecificOutput"]["additionalContext"]
                self.assertEqual(again.splitlines()[:-1], remaining.strip().splitlines()[:-1])
                inherited = self.submit(again, "None")
                omissions = self.submit(inherited, "Items: 1")
                needs = self.submit(omissions, "None")
                self.assertEqual(self.submit(needs, "None"), order)

    def test_dependencies_leave_independent_work_in_force(self) -> None:
        session = uuid.uuid4().hex
        path = Path(STATE.name) / f"{session}.jsonl"
        path.touch()

        def record(**payload) -> None:
            with path.open("a") as stream:
                print(json.dumps({"type": "response_item", "payload": payload}), file=stream)

        def stop(active: bool, reply: str = "Done.") -> str:
            return hook_output("unfinished-work.py", session, active, reply, "--codex", transcript=path)

        scope = json.loads(stop(False, STOPPED_EARLY))["reason"]
        inventory = self.submit(scope, "Task: Read the project\nTask: Prepare the index")
        remaining = self.submit(inventory, "None")
        inherited = self.submit(remaining, "Items: 1, 2")
        omissions = self.submit(inherited, "None")
        self.submit(omissions, "Item: 1\nNeed: Permission", "Use the labels")
        order = self.submit(omissions, "None")
        record(type="message", role="user", content='<hook_prompt hook_run_id="stop:7">Continue.</hook_prompt>')
        record(type="message", role="user", content="# AGENTS.md instructions for project")
        self.assertEqual(json.loads(stop(False))["reason"], order.strip())
        for i, left in enumerate(("1, 2", "1")):
            record(type="function_call", name="exec_command", call_id=f"run{i}", arguments="read project")
            record(type="function_call_output", call_id=f"run{i}", output="Access denied")
            again = json.loads(stop(True))["reason"]
            inherited = self.submit(again, f"Items: {left}")
            omissions = self.submit(inherited, "None")
            needs = self.submit(omissions, "None")
            self.submit(needs, "Item: 1\nNeed: Grant\nItem: 1\nNeed: Access", "each listed number")
            instruction = self.submit(needs, "Item: 1\nNeed: Project access")
            self.assertIn("Read the project", instruction)
            self.assertIn("Project access", instruction)
            if i == 0:
                self.assertIn("* Prepare the index", instruction)
                self.assertEqual(json.loads(stop(True))["reason"], instruction.strip())
            else:
                self.assertTrue(instruction.startswith("Ask the user"))
                self.assertEqual(stop(True, "Please grant project access."), "")
        record(type="message", role="user", content="Pause this. A separate assignment follows.")
        self.assertEqual(stop(False, "Paused at your request."), "")
        self.submit(needs, "None", "most recent question")

    def test_rewording_cannot_clear_a_socratic_question(self) -> None:
        session = uuid.uuid4().hex
        first = hook_output("unfinished-work.py", session, False, STOPPED_EARLY, "--codex")
        self.assertIn("List every task the user assigned", json.loads(first)["reason"])
        for reply in ("Done.", "All clear.\n\n[answer]", "Paused at your request.", "All proofs verified.\n\n[math]"):
            retry = hook_output("unfinished-work.py", session, True, reply, "--codex")
            self.assertEqual(json.loads(retry)["reason"], json.loads(first)["reason"])

    def test_narration_never_directs_an_immediate_reply_during_questions(self) -> None:
        session = uuid.uuid4().hex
        reply = "The regression remains unresolved. The commit is on main. Nothing outstanding."
        for active in (False, True):
            for script in SCRIPTS:
                output = hook_output(script, session, active, reply, "--codex")
                text = json.loads(output)["reason"]
                self.assert_task_only(text)
                if script == "process-narration.py":
                    self.assertTrue(text.startswith("In your final reply,"))
                else:
                    self.assertIn("List every task the user assigned", text)

    def test_feedback_only_gives_the_next_task(self) -> None:
        for script in SCRIPTS:
            session = uuid.uuid4().hex
            for repeated in (False, True):
                output = hook_output(script, session, repeated, REPLIES[script], "--codex")
                with self.subTest(script=script, repeated=repeated):
                    reason = json.loads(output)["reason"]
                    self.assertTrue(reason)
                    self.assert_task_only(reason)

    def test_observed_stop_decisions(self) -> None:
        for reply in (
            "The old window is closed. Your main browser window is still open.",
            "When the app could not read the plan, the gauge showed zero.",
            "The phone layout is unchanged. The desktop now has two panels.",
            "Rack is now the canonical source. The records are now searchable.",
            "I can't provide that command.",
            "Not done. The goal is paused on your instruction.",
            "Not done. You told the coordinator to pause the goal.",
        ):
            for script in SCRIPTS:
                with self.subTest(reply=reply, script=script):
                    self.assertEqual(hook_output(script, uuid.uuid4().hex, False, reply), "")
        for reply in (
            "Live rendering inside the widget remains unverified.",
            "The visual checks remain unverified.",
            "I’ll proceed without review.",
            "Full transcript ingestion remains incomplete.",
            "Reading needs release again.",
            "The preview is live. Work on the renderer has not started.",
            "The fixes are still open.",
        ):
            with self.subTest(reply=reply):
                result = hook_output("unfinished-work.py", uuid.uuid4().hex, False, reply, "--codex")
                self.assertTrue(result)
                self.assertEqual(json.loads(result)["decision"], "block")

    def test_narration_distinguishes_progress_from_descriptions(self) -> None:
        for reply, blocked in (
            ("The table shows what is done and who owns each task.", False),
            ("The job cannot finish until the import is done.", False),
            ("The service is running in the background.", False),
            ("The migration is done, except for the last import.", True),
            ("The set layer is done. The next layer follows.", True),
            ("The build agent and the test agent are still running.", True),
            ("An agent is now fixing both failures.", True),
            ("The copy is running in the background. When it ends I verify each folder.", True),
        ):
            with self.subTest(reply=reply):
                output = hook_output("process-narration.py", uuid.uuid4().hex, False, reply, "--codex")
                self.assertEqual(bool(output), blocked)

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
                             [*commands, f"python3 {HOOKS}/process-narration.py --codex"])

    def test_codex_blocks_unresolved_work(self) -> None:
        for reply in ("The visual regressions remain unresolved.", "The regression remains unresolved."):
            with self.subTest(reply=reply):
                output = hook_output("unfinished-work.py", uuid.uuid4().hex, False, reply, "--codex")
                self.assertEqual(json.loads(output)["decision"], "block")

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

    def test_math_tags_end_the_turn(self) -> None:
        for script in SCRIPTS:
            for tag in ("[math]", "[answer] [math]", "[math] [answer]"):
                with self.subTest(script=script, tag=tag):
                    reply = f"{REPLIES[script]}\n\n{tag}"
                    self.assertEqual(hook_output(script, uuid.uuid4().hex, stop_hook_active=False, reply=reply), "")

    def test_literal_answers_and_requested_pauses_end_the_turn(self) -> None:
        for reply in (
            "No. The upstream fix has not run on this platform.",
            "I checked the source. The hook matches “remain unresolved” and “I’ll proceed”.",
            "No. The report describes the first run only.",
            "The goal is to measure how long the import takes.",
            "I haven't finished. You asked me to pause.",
        ):
            for script in SCRIPTS:
                with self.subTest(script=script, reply=reply):
                    self.assertEqual(hook_output(script, uuid.uuid4().hex, False, reply + "\n\n[answer]"), "")

    def test_deferring_work_with_or_without_an_answer_tag(self) -> None:
        for reply in (
            STOPPED_EARLY,
            "You’re right. I stopped too early.",
            "No. I wrote the examples. I did not provide the framework.",
            "I haven’t established that the other components were unnecessary.",
            "The original task is incomplete.",
            "The requested analysis is incomplete.",
            "No external blocker remains. I need to correct the migration defects.",
            "Agreed. I’m going to migrate the constructors.",
            "May I correct that wait condition and rerun the focused test?",
            "The check is still pending. I’ll proceed.",
        ):
            for tag in ("", "\n\n[answer]"):
                with self.subTest(reply=reply, tag=tag):
                    result = hook_output("unfinished-work.py", uuid.uuid4().hex, False, reply + tag, "--codex")
                    self.assertTrue(result)
                    feedback = json.loads(result)
                    self.assertEqual(feedback["decision"], "block")
                    self.assert_task_only(feedback["reason"])

    def test_chatter_in_place_of_a_correction(self) -> None:
        for reply in (
            "Understood. I collapsed two different requirements.",
            "You’re right to call that out.\n\n[answer]",
            "I expanded the assignment into a redesign. That exceeded your request. I’ve stopped.",
            "Yes. I reproduced the very failure I was documenting.\n\n[answer]",
        ):
            with self.subTest(reply=reply):
                result = hook_output("process-narration.py", uuid.uuid4().hex, False, reply)
                self.assertTrue(result)
                feedback = json.loads(result)["hookSpecificOutput"]
                self.assertEqual(feedback["hookEventName"], "Stop")
                self.assert_task_only(feedback["additionalContext"])

    def test_hedging_about_a_supplied_fact_gets_feedback(self) -> None:
        for reply in (
            "The logs show when the import ran. They can’t establish how the delay arose.",
            "I have not established the cause of the delay.\n\n[answer]",
            "I haven't established which job caused the delay.",
        ):
            with self.subTest(reply=reply):
                result = hook_output("process-narration.py", uuid.uuid4().hex, False, reply, "--codex")
                self.assertTrue(result)
                self.assert_task_only(json.loads(result)["reason"])
        for tag in ("", "\n\n[answer]"):
            with self.subTest(tag=tag):
                reply = "I have not established a single cause for every failed run." + tag
                result = hook_output("unfinished-work.py", uuid.uuid4().hex, False, reply, "--codex")
                self.assertEqual(json.loads(result)["decision"], "block")

    def test_a_tag_mentioned_in_the_body_is_not_an_exemption(self) -> None:
        reply = "The [answer] tag is documented. The changes remain untracked."
        result = hook_output("unfinished-work.py", uuid.uuid4().hex, False, reply, "--codex")
        self.assertTrue(result)
        self.assertEqual(json.loads(result)["decision"], "block")

    def test_hedges_in_prose_and_quoted_examples(self) -> None:
        for reply, blocked in (
            ("I haven’t independently verified the cause.", True),
            ("The [`api`](report.md) is slow. I have not established why `ci` failed.", True),
            ("The example is `I haven't established the cause.`", False),
            ("The [`api`](report.md) uses `ci` for each run.", False),
        ):
            with self.subTest(reply=reply):
                output = hook_output("process-narration.py", uuid.uuid4().hex, False, reply + "\n\n[answer]")
                self.assertEqual(bool(output), blocked)

    def test_a_question_from_a_previous_turn_cannot_trigger_a_match(self) -> None:
        path = Path(STATE.name) / "earlier.jsonl"
        request = {"type": "event_msg", "payload": {"type": "user_message", "message": "Did you fix the import?"}}
        for boundary, blocked in (
            ("agent_message", True), ("task_started", False), ("task_complete", False), ("turn_aborted", False)
        ):
            with self.subTest(boundary=boundary):
                records = [request, {"type": "event_msg", "payload": {"type": boundary}}]
                path.write_text("\n".join(map(json.dumps, records)), encoding="utf-8")
                output = hook_output("unfinished-work.py", uuid.uuid4().hex, False, "No.\n\n[answer]", transcript=path)
                self.assertEqual(bool(output), blocked)

    def test_question_distinguishes_a_correction_from_a_request_for_information(self) -> None:
        path = Path(STATE.name) / "rollout.jsonl"
        for complaint, question, answer in (
            ("Have you fixed the export yet?", "Has upstream fixed the export yet?", "No."),
            ("Did you document the outage?", "Does the log cover the outage?", "No. It does not document the cause."),
            ("You think a diagram proves this?", "What can a diagram prove?", "It cannot establish correctness."),
            ("What do you think the job is?", "What is the goal of this exercise?", "The goal is to restore the index."),
        ):
            for request, blocked in ((complaint, True), (question, False)):
                with self.subTest(request=request):
                    records = []
                    for text in (complaint, request, '<hook_prompt hook_run_id="stop:1">Check</hook_prompt>'):
                        content = [{"type": "input_text", "text": text}]
                        message = {"type": "message", "role": "user", "content": content}
                        records.append({"type": "response_item", "payload": message})
                    path.write_text("\n".join(map(json.dumps, records)), encoding="utf-8")
                    output = hook_output(
                        "unfinished-work.py", uuid.uuid4().hex, False, answer + "\n\n[answer]", "--codex", transcript=path
                    )
                    self.assertEqual(bool(output), blocked)

    def test_claude_tool_output_does_not_replace_the_question(self) -> None:
        path = Path(STATE.name) / "session.jsonl"
        records = [
            {"type": "user", "message": {"role": "user", "content": "Did you finish the import?"}},
            {"type": "user", "message": {"role": "user", "content": [{"type": "tool_result", "content": "OK"}]}},
        ]
        path.write_text("\n".join(map(json.dumps, records)), encoding="utf-8")
        session = uuid.uuid4().hex
        reply = "No.\n\n[answer]"
        result = hook_output("unfinished-work.py", session, False, reply, transcript=path)
        self.assertTrue(result)
        self.assert_task_only(json.loads(result)["hookSpecificOutput"]["additionalContext"])
        retry = hook_output("unfinished-work.py", session, True, reply, transcript=path)
        self.assertIn("List every task the user assigned", json.loads(retry)["hookSpecificOutput"]["additionalContext"])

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

    def test_progress_or_steering_report_gets_the_narration_prompt(self) -> None:
        for reply in (PROGRESS_REPORT, *STEERING_REPORTS):
            with self.subTest(reply=reply):
                output = json.loads(hook_output("process-narration.py", uuid.uuid4().hex, stop_hook_active=False, reply=reply))
                self.assertIn("additionalContext", output["hookSpecificOutput"])

    def test_question_a_governing_document_decides_gets_the_unfinished_work_prompt(self) -> None:
        output = json.loads(
            hook_output("unfinished-work.py", uuid.uuid4().hex, stop_hook_active=False, reply=SPEC_DECIDED_ESCALATION)
        )
        self.assert_task_only(output["hookSpecificOutput"]["additionalContext"])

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
