"""An environment failure and a blocked disk repair reach the owner that repairs them."""

import unittest

from openmath_orchestrator_case import (
    HOLDER,
    OrchestratorCase,
    REPOSITORY,
    blocked_lane,
    held_fleet,
    not_ready,
    recent,
)


class OpenMathRepairTest(OrchestratorCase):
    def test_a_blocked_disk_repair_keeps_a_single_producer_and_retests(self):
        data = held_fleet(blocked_lane("6b6b6b6b", "disk-repair", "vm-disk:B", holder=HOLDER))
        data["allocations.json"][REPOSITORY] = {"state": "not_ready", "reason": "no issue"}
        state, plan = self.decide("cycle:disk-prerequisite", data)
        self.assertEqual(plan["recover"], [])
        self.assertEqual(plan["decisions"]["6b6b6b6b"]["wait"]["kind"], "prerequisite")
        started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:vm-disk:B"]
        self.assertEqual(started["kind"], "send")
        self.assertEqual(started["chat"], HOLDER)
        self.acted(state)
        _, plan = self.decide("cycle:disk-met", data, {"6b6b6b6b:resolved": True})
        self.assertEqual(plan["recover"], ["6b6b6b6b"])

    def remediation(self, outcome):
        answers = {
            REPOSITORY + ":remediation": outcome,
            REPOSITORY + ":remediation-run": "4f00a1b2",
            REPOSITORY + ":remediation-owner": "dzackgarza/ai#158",
        }
        _, plan = self.decide("cycle:remediation-" + outcome, not_ready(), answers)
        return plan["decisions"]["repository:" + REPOSITORY]

    def test_not_ready_without_a_hold_starts_one_remediation(self):
        line = self.remediation("none")
        self.assertIn("--workflow owner-sdd --commission-first --holder", line["command"])
        self.assertIn(
            "lean-categories#30:not-ready-allocation-remediation", line["command"]
        )

    def test_not_ready_after_a_verified_repair_starts_the_next_owner_run(self):
        line = self.remediation("repair-verified")
        self.assertIn("not-ready-allocation-remediation:4f00a1b2", line["command"])
        self.assertIn(".specify/workflows/runs/4f00a1b2/delivery.json", line["command"])

    def test_not_ready_after_diagnosis_reconciles_the_actual_dependency(self):
        line = self.remediation("diagnosis-completed")
        self.assertEqual(line["kind"], "work")
        self.assertIn("dzackgarza/ai#158", line["work"])

    def test_a_broken_tree_and_a_missing_index_get_their_owners(self):
        data = not_ready()
        data["allocations.json"][REPOSITORY] = {
            "state": "tree_error",
            "reason": "cycle in the issue tree",
        }
        _, plan = self.decide("cycle:tree", data, {"b5b62390:writes": "A.lean"})
        tree = plan["decisions"]["repository:" + REPOSITORY]
        self.assertEqual(tree["kind"], "work", tree)
        self.assertIn("itree help maintenance", tree["work"])
        self.assertIn("Send nothing to a chat", tree["work"])
        data["allocations.json"][REPOSITORY] = {
            "state": "no_index",
            "reason": "no lanes.json",
        }
        _, plan = self.decide("cycle:index", data)
        index = plan["decisions"]["repository:" + REPOSITORY]
        self.assertIn("speckit-flow lanes", index["command"])

    def test_a_paused_unblocked_disk_repair_lane_with_an_idle_holder_gets_its_resume_line_with_the_installer_prefix(
        self,
    ):
        data = not_ready(measured=False)
        data["openmath-lanes.json"][REPOSITORY]["lanes"] = {
            "wt": [
                {
                    "run_id": "9c9c9c9c",
                    "workflow": "disk-repair",
                    "work_unit": "vm-disk:9c9c9c9c",
                    "tasks": "",
                    "status": "paused",
                    "state": "paused",
                    "step": "correct",
                    "holder": HOLDER,
                    "updated": recent(),
                }
            ]
        }
        data["allocations.json"][REPOSITORY] = {"state": "not_ready", "reason": "no issue"}
        state, plan = self.decide("cycle:disk-resume", data)
        resume = plan["decisions"]["maintenance"]
        self.assertEqual(resume["kind"], "send", resume)
        self.assertEqual(resume["chat"], HOLDER, resume)
        self.assertIn(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/wt"
            " && speckit-flow next 9c9c9c9c --holder " + HOLDER,
            resume["command"],
        )
        self.assertEqual(
            self.read(state, "maintenance.json"), {"chat": "lean-categories/" + HOLDER}
        )

    def disk_pass(self, state, updated="2026-12-01T00:00:00+00:00", answers=None):
        lane = {**blocked_lane("6b6b6b6b", "disk-repair", "vm-disk:B", holder=HOLDER), "state": state, "updated": updated}
        data = held_fleet(lane)
        data["openmath-lanes.json"][REPOSITORY]["disk"] = None
        data["allocations.json"][REPOSITORY] = {"state": "not_ready", "reason": "no issue"}
        return self.decide("cycle:disk-supersede", data, answers or {})[1]["decisions"]

    def superseded(self, state):
        decisions = self.disk_pass(state)
        self.assertEqual(decisions["maintenance"]["kind"], "send", decisions)
        self.assertIn("--supersede 6b6b6b6b", decisions["maintenance"]["command"])

    def test_the_daily_disk_pass_supersedes_a_blocked_repair(self):
        self.superseded("blocked")

    def test_the_daily_disk_pass_supersedes_an_exhausted_repair(self):
        self.superseded("exhausted")

    def test_the_daily_disk_pass_supersedes_a_stuck_repair(self):
        self.superseded("stuck")

    def test_the_daily_disk_pass_does_not_repeat_a_repair_within_a_day(self):
        self.assertNotIn("maintenance", self.disk_pass("blocked", recent()))

    def test_the_daily_disk_pass_keeps_an_owner_pause(self):
        decisions = self.disk_pass("blocked", answers={"6b6b6b6b:pause": True})
        self.assertNotIn("maintenance", decisions)
        self.assertEqual(decisions["6b6b6b6b"]["wait"]["kind"], "owner_pause")

    def test_the_daily_disk_pass_does_not_preempt_the_head_and_archived_agents_stop(self):
        data = not_ready(measured=False)
        data["resources"]["agents"] = ["lean-categories/chat-gone"]
        data["resources"]["archived"] = ["lean-categories/chat-gone"]
        state, plan = self.decide(
            "cycle:disk-pass", data, {REPOSITORY + ":remediation": "none"}
        )
        stopped = self.read(state, "state.json")["step_results"]["agents"]["output"][
            "data"
        ]["stopped"]
        self.assertEqual(stopped, ["lean-categories/chat-gone"])
        disk = plan["decisions"]["maintenance"]
        self.assertEqual(disk["wait"]["kind"], "order")
        self.assertNotIn("command", disk)
        remediation = plan["decisions"]["repository:" + REPOSITORY]
        self.assertEqual(remediation["kind"], "send")
        self.assertFalse((self.run_directory(state) / "maintenance.json").exists())


if __name__ == "__main__":
    unittest.main()
