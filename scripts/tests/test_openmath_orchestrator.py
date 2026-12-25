import json
import os
import unittest
from pathlib import Path

from openmath_orchestrator_case import (
    HOLDER,
    ISSUE_URL,
    OrchestratorCase,
    REPOSITORY,
    SETTLED_KINDS,
    blocked_lane,
    fixture,
    held_fleet,
    not_ready,
    recent,
)


class OpenMathOrchestratorTest(OrchestratorCase):
    def test_snapshot_includes_connected_projects_without_chats(self):
        source = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
        provider = self.workspace / "openmath-status"
        repositories = {
            "dzackgarza/sage": ["chat-2fbb27da64"],
            "dzackgarza/sage-extensions": [],
            "dzackgarza/lattice-database": [],
            "dzackgarza/lean-cas-dsl": [],
            "dzackgarza/sage-indefinite-port": [],
        }
        projects = [
            {
                "project_name": repo.split("/")[1],
                "repository": {
                    "repository": repo,
                    "state": "active",
                    "operations": ["fetch", "push"],
                },
                "chats": chats,
            }
            for repo, chats in repositories.items()
        ]
        projects.append({"project_name": "default", "repository": None, "chats": []})
        status = [
            {
                "repository": projects[0]["repository"],
                "ref": {"session": repositories["dzackgarza/sage"][0]},
                "active_swarms": [],
                "live": True,
                "state": "Idle",
                "queue": [],
                "turn_model": "openmathos/moonshotai/kimi-k3.1-pro",
            }
        ]
        provider.write_text(
            "#!/usr/bin/env python3\nimport json, sys\nfrom pathlib import Path\n"
            f"projects = {projects!r}\nstatus = {status!r}\n"
            "args = sys.argv[1:]\n"
            "if args == ['github', 'list', '--json']:\n    print(json.dumps(projects))\n"
            "elif args == ['status', '--json']:\n    print(json.dumps(status))\n"
            "elif args[:2] == ['files', 'get'] and args[2] in [p['repository']['repository'] for p in projects if p['repository']]:\n"
            "    if args[2] == 'dzackgarza/sage' and args[3].endswith('/lanes.json'):\n"
            "        Path(args[5]).write_text(json.dumps({'.': []}))\n"
            "    else:\n        sys.exit('no such file or directory')\n"
            "else:\n    sys.exit(f'unexpected provider request {args}')\n"
        )
        provider.chmod(0o755)
        self.env["PATH"] = str(self.workspace) + os.pathsep + self.env["PATH"]
        snapshot = json.loads(self.command(source, "lanes").stdout)
        self.assertEqual(set(snapshot), set(repositories))
        self.assertEqual(
            snapshot["dzackgarza/sage"]["chats"][0]["chat"], "chat-2fbb27da64"
        )
        self.assertEqual(snapshot["dzackgarza/sage"]["lanes"], {".": []})
        for repo, chats in repositories.items():
            if not chats:
                self.assertEqual(snapshot[repo]["chats"], [])
                self.assertIsNone(snapshot[repo]["lanes"])

    def test_filtered_states_take_native_reconciliation_actions(self):
        data = fixture("630ee5f7")
        _, plan = self.decide("cycle:630ee5f7", data)
        self.assertEqual(plan["recover"], [])
        projects = []
        for name, entry in data["openmath-lanes.json"].items():
            for rows in (entry["lanes"] or {}).values():
                for lane in rows:
                    if lane["run_id"]:
                        self.assertIn(lane["run_id"], plan["decisions"])
        for decision in plan["decisions"].values():
            self.assertIn(decision["kind"], SETTLED_KINDS)
            if decision["kind"] != "wait":
                projects.append(decision["repository"])
        self.assertEqual(len(projects), len(set(projects)))

    def test_a_stuck_lane_gets_recovery_instead_of_crashing_selection(self):
        lane = blocked_lane(
            "b7ce3208",
            "owner-sdd",
            REPOSITORY + "#50",
            holder=HOLDER,
            state="stuck",
            step="git-push-plan-repair",
        )
        _, plan = self.decide("cycle:stuck-recovery", held_fleet(lane))
        self.assertEqual(plan["recover"], ["b7ce3208"], plan)

    def test_a_holderless_stuck_lane_recovers_through_the_selected_idle_chat(self):
        repository = "dzackgarza/lattice-database"
        lane = blocked_lane(
            "b7ce3208",
            "owner-sdd",
            repository + "#50",
            holder=None,
            status="failed",
            block="",
            state="stuck",
            step="git-push-plan-repair",
            updated=recent(),
        )
        for repository_busy in (True, False):
            with self.subTest(repository_busy=repository_busy):
                data = held_fleet(
                    lane,
                    repository=repository,
                    issue="https://github.com/dzackgarza/lattice-database/issues/50",
                    checkout=".workers/50",
                )
                chats = data["openmath-lanes.json"][repository]["chats"]
                if repository_busy:
                    chats[1]["state"] = "busy"
                identity = f"cycle:stuck-holderless-{str(repository_busy).lower()}"
                if repository_busy:
                    plan = self.stall(identity, data)
                    decision = plan["decisions"][lane["run_id"]]
                    self.assertEqual(decision["kind"], "wait")
                    self.assertEqual(plan["recover"], [])
                    continue
                state, plan = self.decide(identity, data)
                decision = plan["decisions"][lane["run_id"]]
                self.assertEqual(decision["kind"], "recover", decision)
                self.assertEqual(decision["pick"], "idle", decision)
                self.assertEqual(decision["chat"], chats[0]["chat"], decision)
                self.assertEqual(plan["recover"], [lane["run_id"]], plan)
                self.assertEqual(plan["commands"], [], plan["commands"])
                held = self.held(state)
                self.assertEqual(held["holder"], decision["chat"], held)
                self.assertTrue(held["bind_holder"], held)
                state = self.recover(state, held)
                self.assertEqual(state["status"], "completed", state)
                steps = self.read(state, "state.json")["step_results"]
                approved = steps["check-dispatch"]["output"]["data"]
                target = "lattice-database/" + chats[0]["chat"]
                self.assertEqual(approved["targets"], {lane["run_id"]: target})
                self.assertEqual(
                    approved["target_refs"][lane["run_id"]], chats[0]["ref"]
                )
                (sent,) = [call for call in self.calls() if call["op"] == "say"]
                self.assertEqual(sent["target"], target, sent)
                self.assertIn(f"speckit-flow next {lane['run_id']} --holder {chats[0]['chat']}", sent["text"])
                self.assertLess(sent["text"].index("cat "), sent["text"].index("speckit-flow next"))

    def test_only_the_ordered_holder_can_run_across_cycles_and_checkouts(self):
        feature = "specs/010-source-owner"
        first = blocked_lane("05306e39", "research-task", feature + ":T001",
                             feature=feature, tasks="T001", holder=HOLDER)
        later = blocked_lane("d78df40b", "research-task", feature + ":T002",
                             feature=feature, tasks="T002", holder="chat-704c0dbcae")
        data = held_fleet(first, later)
        for index in range(2):
            _, plan = self.decide(f"cycle:order-{index}", data, {"05306e39:resolved": True})
            self.assertEqual(plan["recover"], ["05306e39"])
            self.assertEqual(plan["decisions"]["d78df40b"]["wait"]["kind"], "order")
            data["openmath-lanes.json"][REPOSITORY]["lanes"] = {"elsewhere": [later], ".": [first]}

    def test_answers_are_typed_before_any_decision(self):
        state = self.collect("cycle:typed", not_ready())
        self.assertEqual(state["current_step_id"], "answer", state)
        question = self.read(state, "questions.json")[0]
        self.assertEqual(question["id"], REPOSITORY + ":remediation", question)
        (self.run_directory(state) / "answers.json").write_text(
            json.dumps({question["id"]: {"value": "maybe", "evidence": ""}})
        )
        refused = self.command(
            self.runner,
            "advance",
            state["run_id"],
            state["occurrence_id"],
            "answered",
            ok=False,
        )
        output = refused.stdout + refused.stderr
        self.assertIn(question["id"] + " needs one of", output)
        self.assertIn(question["id"] + " needs an evidence locator", output)
        self.assertFalse((self.run_directory(state) / "plan.json").exists())

    def test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate(
        self,
    ):
        workflow = (
            Path(__file__).resolve().parents[2]
            / "spec-kit/workflows/openmath-orchestrator.yml"
        ).read_text()
        self.assertNotIn("id: capacity", workflow)
        self.assertNotIn("low_disk", workflow)
        answers = {
            "369f4aca:resolved": False,
            "369f4aca:owner": "environment",
            "369f4aca:operation": "lake build needs 60 GiB and 47 GiB are available",
        }
        feature = "specs/200-reader-facing-editorial"
        data = held_fleet(blocked_lane("369f4aca", "research-task", feature + ":T001",
                                        feature=feature, tasks="T001", holder=HOLDER))
        _, plan = self.decide("cycle:fit", data, answers)
        self.assertEqual(plan["decisions"]["369f4aca"]["wait"]["kind"], "prerequisite")
        owner = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:{feature}:T001"]
        self.assertIn("disk-repair owner", owner["line"])
        self.assertIn("lake build needs 60 GiB", owner["line"])
        self.assertEqual(plan["work"], [])

    def test_ordinary_write_at_forty_gib_is_not_capacity_blocked(self):
        data = not_ready()
        data["resources"]["disk"] = {
            "available_bytes": 40 * 2**30,
            "total_bytes": 265 * 2**30,
        }
        data["allocations.json"][REPOSITORY] = {
            "state": "ready",
            "issue": ISSUE_URL,
            "head": {"issue": ISSUE_URL, "feature": "", "task": "", "artifact": "", "run_ids": []},
            "action": {"kind": "issue", "checkout": "."},
        }
        state, plan = self.decide(
            "cycle:forty-gib", data, {"b5b62390:writes": "A.lean"}
        )
        self.assertEqual(self.read(state, "facts.json")["capacity"], "free")
        start = plan["decisions"]["repository:" + REPOSITORY]
        self.assertEqual(start["kind"], "start", start)
        self.assertIn("speckit-flow allocate --lanes", start["command"])

    def test_independent_projects_with_many_live_agents_are_not_capped(self):
        feature = "specs/010-source-owner"
        data = held_fleet(blocked_lane("14bb1eab", "research-task", feature + ":T001", feature=feature,
                                        tasks="T001", holder=HOLDER))
        other = "dzackgarza/another"
        data["openmath-lanes.json"][other] = {"lanes": {}, "chats": [
            {"chat": "live", "state": "idle", "queued": [],
             "ref": {"team": "test", "project": "other", "session": "live"}}]}
        issue = f"https://github.com/{other}/issues/4"
        data["allocations.json"][other] = {
            "state": "ready", "issue": issue, "action": {"kind": "issue", "checkout": "."},
            "head": {"issue": issue, "feature": "", "task": "", "artifact": "", "run_ids": []},
        }
        data["resources"]["agents"] = ["another/live"] + [f"other/chat-{i}" for i in range(50)]
        _, plan = self.decide("cycle:live-reuse", data)
        ready = "repository:" + other
        owner = f"{REPOSITORY}:prerequisite:environment:{feature}:T001"
        self.assertEqual(plan["decisions"][ready]["kind"], "start")
        self.assertEqual(plan["decisions"][owner]["kind"], "send")
        self.assertCountEqual([row["id"] for row in plan["commands"]], [ready, owner])

    def test_cycle_requires_concrete_action_before_pause(self):
        data = not_ready()
        data["openmath-lanes.json"][REPOSITORY]["lanes"] = {}
        data["allocations.json"][REPOSITORY] = {
            "state": "not_ready",
            "reason": "held",
            "held_by": [{"run_id": "x"}],
        }
        _, plan = self.decide("cycle:pause-guard", data)
        self.assertEqual(len(plan["work"]), 1)
        self.assertIn("held assignment lacks", plan["work"][0]["work"])
        self.assertFalse(plan["commands"])
        self.assertFalse(plan["recover"])

    def test_a_new_session_starting_a_cycle_replaces_the_open_cycle_and_reads_the_lanes_again(
        self,
    ):
        first = self.collect("openmath-cycle:20261210T103603Z", not_ready())
        second = json.loads(
            self.command(
                self.runner,
                "start",
                "--workflow",
                "openmath-orchestrator",
                "openmath-cycle:20261210T104030Z",
            ).stdout
        )
        self.assertNotEqual(second["run_id"], first["run_id"], second)
        self.assertEqual(second["current_step_id"], "answer", second)
        followed = json.loads(self.command(self.runner, "next", first["run_id"]).stdout)
        self.assertEqual(followed["run_id"], second["run_id"], followed)


if __name__ == "__main__":
    unittest.main()
