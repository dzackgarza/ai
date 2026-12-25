"""A recovery reaches exactly the held checkout, once, and only when the upload is confirmed."""

import hashlib
import json
import unittest

from openmath_orchestrator_case import (
    OrchestratorCase,
    recent,
)


class OpenMathRecoveryTest(OrchestratorCase):
    def test_sibling_recovery_reaches_only_the_held_checkout(self):
        checkout = "../work/planner-t005-575c1e8"
        state, held = self.held_recovery("cycle:sibling", checkout=checkout)
        run = held["run_id"]
        holder = held["holder"]
        target = f"lean-categories/{holder}"
        state = self.recover(state, held)
        directory = self.run_directory(state)
        attachment = directory / "attachments" / (run + ".md")
        digest = hashlib.sha256(attachment.read_bytes()).hexdigest()
        receipt = self.read(state, "receipts.json")[run]
        self.assertEqual(receipt["attachment_sha256"], digest)
        put, send = self.calls()
        self.assertEqual(send["target"], target)
        root = self.workspace.parent / "repo"
        staged = root / put["args"][2]
        self.assertTrue(staged.resolve().is_relative_to(root))
        self.assertEqual(staged.read_bytes(), attachment.read_bytes())

        self.command("git", "init", "-q", "-b", "main", root)
        self.command("git", "-C", root, "-c", "user.name=Test", "-c", "user.email=test@example.org",
                     "commit", "-qm", "fixture", "--allow-empty")
        worktree = (root / checkout).resolve()
        self.command("git", "-C", root, "worktree", "add", "--detach", worktree)
        directory = worktree / ".specify/workflows/runs" / run
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps({"run_id": run}))
        (directory / "holder").write_text(holder)
        receiver = self.workspace.parent / "bin/speckit-flow"
        receiver.write_text('#!/bin/sh\nprintf "%s %s\\n" "$PWD" "$*"\n')
        receiver.chmod(0o755)
        command = send["text"].removeprefix(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && "
        )
        self.assertNotEqual(command, send["text"])
        received = self.command("bash", "-c", command)
        self.assertIn(attachment.read_text() + f"{worktree} next {run}", received.stdout)
        recovery = directory / "recovery.md"
        self.assertEqual(recovery.read_bytes(), attachment.read_bytes())

        staged.write_text("replacement")
        refused = self.command("bash", "-c", command, ok=False)
        self.assertNotEqual(refused.returncode, 0)
        self.assertNotIn("replacement", refused.stdout)
        self.assertEqual(recovery.read_bytes(), attachment.read_bytes())
        staged.write_bytes(attachment.read_bytes())
        self.command("git", "-C", root, "worktree", "move", worktree, self.workspace.parent / "moved")
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(json.dumps({"run_id": run}))
        (directory / "holder").write_text(holder)
        refused = self.command("bash", "-c", command, ok=False)
        self.assertNotEqual(refused.returncode, 0)
        self.assertFalse(recovery.exists())
        self.assertNotIn(attachment.read_text(), refused.stdout)

    def test_a_project_root_recovery_uploads_to_the_repository_spelling_of_its_path(
        self,
    ):
        state, held = self.held_recovery("cycle:root-1", checkout=".")
        state = self.recover(state, held)
        self.assertEqual(state["status"], "completed", state)
        (put,) = [call for call in self.calls() if call["op"] == "put"]
        self.assertEqual(
            put["args"][2],
            f".specify/workflows/runs/{held['run_id']}/recovery.md",
            put,
        )

    def deliver_first(self):
        state, held = self.held_recovery("cycle:receipt-1")
        self.assertIsNone(held["since_delivery"], held)
        state = self.recover(state, held)
        self.assertEqual(state["status"], "completed", state)
        steps = self.read(state, "state.json")["step_results"]
        self.assertEqual(steps["dispatch"]["output"]["data"]["decision"], "intervened")
        recorded = steps["check-returns"]["output"]["data"][held["run_id"]]
        self.assertEqual(
            recorded["delivered_state"],
            {"step": held["step"], "updated": held["updated"]},
            recorded,
        )
        attachment = (
            self.run_directory(state) / "attachments" / (held["run_id"] + ".md")
        ).read_text()
        self.assertTrue(
            attachment.startswith(
                "# Current action\n\nWork on the frozen packet's review receipt now"
            ),
            attachment,
        )
        self.assertEqual(recorded["last_sent"], attachment.split("\n")[2], recorded)
        sends = [call for call in self.calls() if call["op"] == "say"]
        self.assertEqual(
            [call["target"] for call in sends], ["lean-categories/chat-704c0dbcae"]
        )
        self.assertIn(
            f"cat .specify/workflows/runs/{held['run_id']}/recovery.md && speckit-flow next {held['run_id']}",
            sends[0]["text"],
        )
        return recorded

    def test_a_delivery_receipt_does_not_discharge_a_remedy_the_holder_never_took_up(
        self,
    ):
        first = self.deliver_first()
        state, held = self.held_recovery("cycle:receipt-2")
        self.assertEqual(held["since_delivery"], "unchanged", held)
        self.assertEqual(held["attempted_attachments"], [first["attachment"]], held)
        state = self.recover(
            state, held, ok=False, effect="The native run did not move after the delivery"
        )
        self.assertEqual((state["status"], state["current_step_id"]), ("failed", "cycle-action-evidence"), state)
        steps = self.read(state, "state.json")["step_results"]
        self.assertNotIn(held["run_id"], steps["check-dispatch"]["output"]["data"]["targets"])
        row = self.read(state, "returns.json")[held["run_id"]]
        self.assertEqual(row["wait"]["kind"], "dependency")
        self.assertFalse((self.run_directory(state) / "attachments" / (held["run_id"] + ".md")).exists())

    def test_a_remedy_repeated_after_the_native_run_moved_waits_for_the_coordinator(
        self,
    ):
        self.deliver_first()
        state, held = self.held_recovery(
            "cycle:receipt-moved", updated=recent(0.5)
        )
        self.assertEqual(held["since_delivery"], "changed", held)
        state = self.recover(
            state, held, effect="Moved", reconciliation="oc_1 delivered"
        )
        row = self.read(state, "returns.json")[held["run_id"]]
        self.assertEqual(row["wait"]["kind"], "dependency", row)
        self.assertIn("escalate to the coordinator", row["wait"]["evidence"])
        self.assertNotIn(
            held["run_id"],
            self.read(state, "state.json")["step_results"]["check-dispatch"]["output"][
                "data"
            ]["targets"],
        )

    def test_a_readback_that_differs_from_the_approved_attachment_sends_nothing(self):
        state, held = self.held_recovery("cycle:readback")
        (self.fake / "corrupt").write_text("stale header\n")
        state = self.recover(state, held, ok=False)
        self.assertEqual((state["status"], state["current_step_id"]), ("failed", "cycle-action-evidence"), state)
        steps = self.read(state, "state.json")["step_results"]
        self.assertEqual(steps["dispatch"]["output"]["data"]["decision"], "waiting")
        self.assertEqual(
            steps["check-returns"]["output"]["data"][held["run_id"]]["wait"]["kind"],
            "uncertain",
        )
        self.assertEqual([call for call in self.calls() if call["op"] == "say"], [])

    def test_an_upload_the_service_does_not_confirm_sends_nothing_and_is_no_progress(
        self,
    ):
        state, held = self.held_recovery("cycle:upload-refused")
        refusal = "The service did not confirm 1233 bytes at recovery.md."
        (self.fake / "refuse-put").write_text(refusal)
        state = self.recover(state, held, ok=False)
        self.assertEqual((state["status"], state["current_step_id"]), ("failed", "cycle-action-evidence"), state)
        steps = self.read(state, "state.json")["step_results"]
        self.assertEqual(steps["dispatch"]["output"]["data"]["decision"], "waiting")
        wait = steps["check-returns"]["output"]["data"][held["run_id"]]["wait"]
        self.assertEqual(wait["kind"], "uncertain", wait)
        self.assertIn(refusal, wait["evidence"])
        self.assertEqual([call for call in self.calls() if call["op"] == "say"], [])

    def test_a_dispatch_failure_that_repeats_is_filed_as_one_issue(
        self,
    ):
        refusal = "The service did not confirm 1233 bytes at recovery.md."
        (self.fake / "refuse-put").write_text(refusal)
        state, held = self.held_recovery("cycle:refused-1")
        state = self.recover(state, held, ok=False)
        first = self.read(state, "state.json")["step_results"]["check-returns"][
            "output"
        ]["data"][held["run_id"]]["wait"]
        self.assertNotIn("filed", first)
        self.assertEqual([call for call in self.calls() if call["op"] == "gh"], [])
        for cycle, updated in (
            ("cycle:refused-2", recent(0.5)),
            ("cycle:refused-3", recent(0.25)),
        ):
            state, held = self.held_recovery(cycle, updated=updated)
            state = self.recover(state, held, reconciliation="upload refused", resolved_delivery=True,
                                 next="reconcile the failed transport for " + cycle)
            self.assertEqual(state["status"], "completed", state)
            wait = self.read(state, "state.json")["step_results"]["check-returns"][
                "output"
            ]["data"][held["run_id"]]["wait"]
            self.assertEqual(wait["kind"], "uncertain", wait)
            self.assertEqual(
                wait["filed"], "https://github.com/dzackgarza/ai/issues/900", wait
            )
        created = [
            call
            for call in self.calls()
            if call["op"] == "gh"
            and call["args"][:2] == ["api", "repos/dzackgarza/ai/issues"]
        ]
        self.assertEqual(len(created), 1, created)
        self.assertIn(refusal, created[0]["args"][5])


if __name__ == "__main__":
    unittest.main()
