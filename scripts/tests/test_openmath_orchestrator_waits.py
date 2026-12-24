"""A wait sends nothing, and a lane that waits is read before its holder is asked."""

import unittest

from openmath_orchestrator_case import (
    DEAD,
    HOLDER,
    OrchestratorCase,
    REPOSITORY,
    blocked_lane,
    held_fleet,
    native_head,
    not_ready,
)


class OpenMathWaitTest(OrchestratorCase):
    def test_wait_decisions_do_not_emit_commands(self):
        feature = "specs/010-source-owner"
        data = held_fleet(blocked_lane("14bb1eab", "research-task", feature + ":T001", feature=feature,
                                        tasks="T001", holder=HOLDER, updated=DEAD))
        data["resources"]["meter"]["rows"][0]["pct_used"] = 100
        state, plan = self.decide("cycle:wait-command-filter-full", data)
        self.assertEqual(plan["commands"], [])
        stopped = plan["decisions"].pop("monitor")
        self.assertEqual(stopped["kind"], "work")
        self.assertEqual(stopped["repository"], "dzackgarza/ai")
        self.assertIn("run 14bb1eab", stopped["work"])
        self.assertIn("workflow-design", stopped["work"])
        self.assertEqual([row["id"] for row in plan["work"]], ["monitor"])
        for decision in plan["decisions"].values():
            self.assertEqual(decision["kind"], "wait")
            self.assertFalse(set(decision) & {"command", "line", "chat"})
        actions = self.run_directory(state) / "actions.sh"
        self.assertNotIn("@CHAT@", actions.read_text())
        self.command("bash", actions)
        self.assertEqual(self.calls(), [])
        data["resources"]["meter"]["rows"][0]["pct_used"] = 5
        _, free = self.decide("cycle:wait-command-filter-free", data)
        self.assertEqual(len(free["commands"]), 1)
        self.assertNotIn("@CHAT@", free["commands"][0]["command"])

    def test_a_blocked_research_run_with_an_idle_holder_reads_its_prerequisite_first(
        self,
    ):
        feature = "specs/010-source-owner"
        data = held_fleet(
            blocked_lane(
                "14bb1eab",
                "research-task",
                feature + ":T001",
                feature=feature,
                holder=HOLDER,
            )
        )
        state, plan = self.decide("cycle:research-unmet", data)
        self.assertEqual(plan["recover"], [], plan["recover"])
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:{feature}:T001"]
        self.assertEqual(started["kind"], "send", started)
        self.acted(state)
        met = {"14bb1eab:resolved": True}
        state, plan = self.decide("cycle:research-met", data, met)
        self.assertEqual(plan["recover"], ["14bb1eab"], plan["recover"])
        state = self.recover(state, self.held(state), ok=False)
        self.assertEqual((state["status"], state["current_step_id"]), ("failed", "cycle-action-evidence"), state)
        self.assertIn("14bb1eab", self.read(state, "continuations.json"))
        stalled = state["run_id"]
        waited = self.read(state, "state.json")["step_results"]["check-returns"]
        self.assertEqual(
            waited["output"]["data"]["14bb1eab"]["wait"]["kind"], "dependency", waited
        )
        data["allocations.json"][REPOSITORY]["state"] = "tree_error"
        state, plan = self.decide("cycle:research-met-again", data, met)
        self.assertEqual(plan["recover"], [])
        self.assertEqual(len(plan["work"]), 2)
        self.assertIn(f"stalled_cycle: dzackgarza/openmath-status run {stalled}", plan["decisions"]["monitor"]["work"])
        self.assertEqual(state["current_step_id"], "host-work")
        self.assertFalse((self.run_directory(state) / "work.json").exists())

    def test_a_pending_review_without_an_idle_holder_starts_its_reviewer(self):
        data = not_ready()
        lane = data["openmath-lanes.json"][REPOSITORY]["lanes"][
            ".scratch/wt248-native-recovery"
        ][0]
        lane.update(state="review_pending", holder="chat-gone", request="reviews/r1")
        data["allocations.json"][REPOSITORY].update(head=native_head(lane), held_by=[lane])
        state, plan = self.decide(
            "cycle:review-chosen", data, {"b5b62390:reviewer": HOLDER}
        )
        chosen = plan["decisions"]["b5b62390"]
        self.assertIn(
            "openmath-status say --if-idle --json lean-categories/" + HOLDER,
            chosen["command"],
        )
        self.assertIn("--workflow review --holder " + HOLDER, chosen["command"])
        self.acted(state)
        _, plan = self.decide(
            "cycle:review-new",
            data,
            {"b5b62390:reviewer": "new", "b5b62390:model": "reviewer-model"},
        )
        created = plan["decisions"]["b5b62390"]
        self.assertTrue(
            created["command"].startswith(
                "openmath-status new dzackgarza/lean-categories --json --model reviewer-model"
            ),
            created,
        )


if __name__ == "__main__":
    unittest.main()
