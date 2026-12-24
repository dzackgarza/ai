"""A lane that waits on other work gets that work started, and a wait sends nothing."""

import json
import unittest

from openmath_orchestrator_case import (
    HOLDER,
    ISSUE_URL,
    OrchestratorCase,
    REPOSITORY,
    blocked_lane,
    held_fleet,
    native_head,
    not_ready,
    recent,
)


class OpenMathPrerequisiteTest(OrchestratorCase):
    def test_a_retired_lane_with_no_ready_allocation_starts_its_planning_owner_once(
        self,
    ):
        feature = "specs/200-reader-facing-editorial"
        data = held_fleet(blocked_lane("1a658aad", "writing", feature + ":T001", feature=feature,
                                        tasks="T001", holder=HOLDER, state="retired_workflow"))
        state, plan = self.decide("cycle:retired", data)
        start = f"{REPOSITORY}:prerequisite:planning:{feature}:T001"
        self.assertEqual(plan["decisions"]["1a658aad"]["wait"]["kind"], "prerequisite")
        self.assertIn("planning authority", plan["decisions"][start]["line"])
        self.assertEqual(len(plan["commands"]), 1)
        self.acted(state)
        self.assertEqual([call for call in self.calls() if call["op"] == "gh"], [])

    def test_an_agent_owned_prerequisite_starts_its_owner_and_later_cycles_follow_uptake(
        self,
    ):
        feature = "specs/010-source-owner"
        identity = "prerequisite:source-authority:" + feature + ":T001"
        first = "chat-c58301bdbe"
        operation = "Restore source access for the first obligation"
        answers = {
            "14bb1eab:resolved": False,
            "14bb1eab:owner": "source-authority",
            "14bb1eab:operation": operation,
        }

        def fleet(*helpers):
            data = not_ready()
            blocked = {
                "block": "The original source is missing.",
                "holder": first,
                "feature": feature,
                "handed": 0,
                "run_id": "14bb1eab",
                "state": "blocked",
                "status": "paused",
                "step": "execute-task",
                "tasks": "T001",
                "updated": recent(),
                "work_unit": feature + ":T001",
                "workflow": "research-task",
            }
            data["openmath-lanes.json"][REPOSITORY]["lanes"] = {
                ".": [blocked, *helpers]
            }
            data["allocations.json"][REPOSITORY] = {
                "state": "not_ready",
                "issue": ISSUE_URL,
                "reason": "an open run holds " + feature,
                "held_by": [{"run_id": "14bb1eab"}],
                "head": native_head(blocked),
            }
            return data

        state, plan = self.decide("cycle:prerequisite-1", fleet(), answers)
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane.get("kind"), "wait", lane)
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        self.assertEqual(plan["work"], [], plan["work"])
        started = plan["decisions"][f"{REPOSITORY}:{identity}"]
        self.assertEqual((started["kind"], started["chat"]), ("send", first), started)
        self.assertIn(
            f"speckit-flow start --workflow systemic-investigation --holder {first} {identity}",
            started["command"],
        )
        self.assertIn(operation, started["command"])
        self.acted(state)
        self.assertEqual([call for call in self.calls() if call["op"] == "gh"], [])
        self.assertEqual(
            [call["target"] for call in self.calls() if call["op"] == "say"],
            ["lean-categories/" + first],
        )

        helper = {
            "handed": 0,
            "holder": first,
            "run_id": "7a7a7a7a",
            "state": "paused",
            "status": "paused",
            "step": "intake",
            "updated": recent(),
            "work_unit": identity,
            "workflow": "systemic-investigation",
        }
        state, plan = self.decide("cycle:prerequisite-2", fleet(helper), answers)
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        self.assertIn("7a7a7a7a", lane["wait"]["evidence"])
        self.assertNotIn(f"{REPOSITORY}:{identity}", plan["decisions"])
        taken = plan["decisions"]["7a7a7a7a"]
        self.assertEqual((taken["kind"], taken["chat"]), ("send", first), taken)
        self.assertIn(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/."
            " && speckit-flow next 7a7a7a7a --holder " + first,
            taken["command"],
        )

        self.acted(state)
        state, plan = self.decide("cycle:prerequisite-3", fleet(), answers)
        again = plan["decisions"][f"{REPOSITORY}:{identity}"]
        self.assertEqual((again["kind"], again["chat"]), ("send", first), again)
        self.acted(state)
        self.assertEqual(again["attempt"], 2, again)
        self.assertIn(identity, again["command"])
        self.assertIn(first, again["line"])

        helper.update(state="blocked", block="Publication needs source authority.")
        owners = {
            **answers,
            "7a7a7a7a:owner": "source-authority",
            "7a7a7a7a:operation": "Publish review",
        }
        state, plan = self.decide("cycle:owner-blocked", fleet(helper), owners)
        evidence = self.read(state, "answers.json")
        self.assertNotIn("7a7a7a7a:writes", evidence)
        self.assertNotIn("14bb1eab:writes", evidence)
        self.assertEqual(plan["commands"], [])
        self.assertEqual([w["id"] for w in plan["work"]], [f"{REPOSITORY}:{identity}"])
        self.assertIn("Publish review", plan["work"][0]["work"])
        self.assertIn(operation, plan["work"][0]["work"])
        self.assertEqual(state["current_step_id"], "host-work")
        result = {plan["work"][0]["id"]: {"outcome": "done", "evidence": "owner receipt"}}
        (self.run_directory(state) / "work.json").write_text(json.dumps(result))
        self.assertEqual(self.advance(state, "recorded")["status"], "completed")

    def test_busy_repository_cannot_spawn_a_prerequisite_in_another_chat(self):
        data = held_fleet(blocked_lane("14bb1eab", "research-task", "specs/010-source-owner:T001"))
        for chat in data["openmath-lanes.json"][REPOSITORY]["chats"]:
            chat["state"] = "busy"
        plan = self.stall("cycle:prerequisite-busy", data)
        self.assertEqual(plan["decisions"]["14bb1eab"]["wait"]["kind"], "active_writer")
        self.assertFalse(plan["commands"])
        self.assertFalse(plan["recover"])

    def test_an_unfinished_definition_returns_to_its_holder_without_a_proxy(self):
        data = held_fleet(blocked_lane(
            "14bb1eab", "research-plan", "specs/010-source:T003:statement", holder=HOLDER,
            step="formalize-statement", block="The helper checks but its consumer fails.",
        ))
        answers = {"14bb1eab:owner": "assigned-researcher", "14bb1eab:operation": "use the helper in the definition"}
        state, plan = self.decide("cycle:own-definition", data, answers)
        self.assertEqual(plan["recover"], ["14bb1eab"])
        self.assertFalse(any(":prerequisite:" in key for key in plan["decisions"]))
        held = self.held(state)
        self.assertEqual(held["holder"], HOLDER)
        self.assertEqual(held["research_operation"], answers["14bb1eab:operation"])
        state = self.recover(state, held, available=False, ok=False)
        self.assert_stalled(state)
        self.assertFalse(any(c["op"] == "say" for c in self.calls()))
        self.assertEqual(self.read(state, "returns.json")["14bb1eab"]["wait"]["kind"], "dependency")


if __name__ == "__main__":
    unittest.main()
