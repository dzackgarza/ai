import json
import os
import re
import shlex
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

NOT_READY = ("allocations.json", "openmath-lanes.json")
LEAF_NOT_READY = ("leaf-allocations.json", "leaf-openmath-lanes.json")
REPOSITORY = "dzackgarza/lean-categories"
ISSUE = "dzackgarza/lean-categories#30"
LEAF_ISSUE = "dzackgarza/lean-cas-dsl-leaf-contracts#1"
HOLDER = "chat-c58301bdbe"


class OpenMathOrchestratorTest(unittest.TestCase):
    def setUp(self):
        home = Path(
            self.enterContext(
                tempfile.TemporaryDirectory(prefix="openmath-cycle-test-")
            )
        )
        shared = home / "ai"
        source = Path(__file__).resolve().parents[2]
        self.workspace = home / "project"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in (
            "speckit-flow",
            "lean_statement.py",
            "lean_actions.py",
            "systemic_investigation.py",
        ):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        for workflow in (
            "openmath-orchestrator.yml",
            "systemic-investigation.yml",
            "owner-sdd.yml",
        ):
            shutil.copy2(
                source / "spec-kit/workflows" / workflow,
                shared / "spec-kit/workflows",
            )
        shutil.copytree(
            source / "opencode/skills/systematic-debugging",
            shared / "opencode/skills/systematic-debugging",
        )
        (self.workspace / ".specify/memory").mkdir(parents=True)
        (self.workspace / ".specify/memory/constitution.md").write_text(
            "Follow the approved task order.\n"
        )
        (self.workspace / ".specify/integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        cache = os.environ.get("UV_CACHE_DIR") or str(
            Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "uv"
        )
        self.env = {
            **os.environ,
            "HOME": str(home),
            "UV_CACHE_DIR": cache,
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null",
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        for name in (
            "GIT_INDEX_FILE",
            "SPECKIT_GIT_RUN",
            "SPECKIT_GIT_STEP",
            "SPECKIT_COMMIT_MESSAGE_FILE",
        ):
            self.env.pop(name, None)
        self.command("git", "init", "-q", "-b", "main")

    def command(self, *args, ok=True):
        result = subprocess.run(
            list(map(str, args)),
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=60,
            check=False,
        )
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def advance(self, state, result):
        return json.loads(
            self.command(
                self.runner, "advance", state["run_id"], state["occurrence_id"], result
            ).stdout
        )

    def cycle(self, identity):
        started = json.loads(
            self.command(
                self.runner, "start", "--workflow", "openmath-orchestrator", identity
            ).stdout
        )
        self.assertEqual(started["current_step_id"], "agents", started)
        return self.advance(started, "none")

    def complete_investigation(self, started, verified):
        run_directory = self.workspace / ".specify/workflows/runs" / started["run_id"]
        intake = {
            "behavior": "Route a non-held allocation refusal into a native repair",
            "symptom": "The repository remains not_ready with no held_by",
            "operation": [
                "speckit-flow",
                "allocate",
                "--lanes",
                "captured-cycle/openmath-lanes.json",
            ],
            "environment": "Captured OpenMath cycle e0563242",
            "starting_revision": "4235af68e45c0e2a5461a139ff0199fc1a722fbc",
            "ownership": "spec-kit/workflows/openmath-orchestrator.yml",
            "evidence": [
                "/dev/shm/opencode-orchestrator/not-ready-remediation-red.log"
            ],
            "reproduction": {
                "kind": "reproduced",
                "locator": "/dev/shm/opencode-orchestrator/not-ready-remediation-red.log",
            },
        }
        (run_directory / "intake.json").write_text(json.dumps(intake))
        session = "ses_d87057280ffeX3NysMA50wKsMM"
        children = [
            {"locator": f"outcome session {session} child {index}", "unprocessed": True}
            for index in range(6)
        ]
        invocation = {
            "record_type": "session_part",
            "session_id": session,
            "action": "question",
            "locator": f"session_part question invocation in {session}",
        }
        incident = {
            "incident": "dzackgarza/ai#141-f1",
            "invocation": invocation,
            "outcome": {
                "record_type": "session_v2",
                "unattended": True,
                "modal": True,
                "completed_children": children,
            },
            "completed_child_results": children,
        }
        configuration = {
            "locator": "opencode debug agents effective permissions",
            "orchestrator_question": {
                "agent": "orchestrator",
                "action": "question",
                "resolved": "allow",
                "matched_action": "*",
                "later_matching_denials": [],
            },
            "orchestrator_edit": {
                "agent": "orchestrator",
                "action": "edit",
                "resolved": "allow",
                "matched_action": "*",
                "later_matching_denials": [],
            },
            "general_question": {
                "agent": "general",
                "action": "question",
                "resolved": "deny",
                "matched_action": "question",
                "later_matching_denials": [],
            },
        }
        (run_directory / "incident.json").write_text(json.dumps(incident))
        (run_directory / "configuration.json").write_text(json.dumps(configuration))
        state = self.advance(started, "recorded")
        if not verified:
            claim = {
                "kind": "narrative",
                "premise": "A non-held allocation refused the next task",
                "conclusion": "The planning owner must repair the refusal source",
            }
            owner = {
                "kind": "workflow",
                "locator": "spec-kit/workflows/openmath-orchestrator.yml",
            }
            diagnosis = {
                "conclusion": "The planning owner must repair the refusal source",
                "owner": owner,
                "evidence": ["captured-cycle/allocations.json"],
            }
            (run_directory / "claim.json").write_text(json.dumps(claim))
            (run_directory / "owner.json").write_text(json.dumps(owner))
            (run_directory / "diagnosis.json").write_text(json.dumps(diagnosis))
            state = self.advance(state, "diagnosis-only")
            return self.advance(state, "delivered")
        claim = {
            "kind": "permission_admitted_action",
            "agent": "orchestrator",
            "action": "question",
        }
        owner = {
            "kind": "harness-permission",
            "path": "opencode/agents/orchestrator.md",
        }
        admission = {
            "kind": "f1-modal-question-permission",
            "conclusion": claim,
            "owner": owner,
            "evidence": [
                invocation["locator"],
                configuration["locator"],
                *(child["locator"] for child in children),
            ],
        }
        assignment = started["work_unit"]
        issue = assignment.split(":", 1)[0]
        commission = {
            "issue": issue,
            "assignment": {"issue": issue},
            "admission": admission,
            "conclusion": claim,
            "owner": owner,
            "evidence": admission["evidence"],
            "repository": issue.split("#", 1)[0],
            "checkout": str(self.workspace),
            "repair_workflow": "owner-sdd",
            "route": {
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": assignment,
            },
            "delivery": {"kind": "native-main", "remote": "origin"},
            "original_operation": {
                "operation": [
                    "speckit-flow",
                    "allocate",
                    "--lanes",
                    "captured-cycle/openmath-lanes.json",
                ],
                "expected_evidence": ["captured-cycle/allocations.json"],
            },
            "red_regression": "/dev/shm/opencode-orchestrator/not-ready-remediation-red.log",
            "enforcement": "pending",
        }
        (run_directory / "claim.json").write_text(json.dumps(claim))
        (run_directory / "owner.json").write_text(json.dumps(owner))
        state = self.advance(state, "mechanical")
        (run_directory / "commission-input.json").write_text(json.dumps(commission))
        state = self.advance(state, "sealed")
        self.command("git", "init", "-q", "--bare", self.workspace / "origin.git")
        self.command("git", "remote", "add", "origin", self.workspace / "origin.git")
        self.command(
            "git",
            "-c",
            "user.name=Fixture",
            "-c",
            "user.email=fixture@example.invalid",
            "commit",
            "-q",
            "--allow-empty",
            "-m",
            "fixture",
        )
        self.command("git", "push", "-q", "origin", "main")
        tested = self.command("git", "rev-parse", "HEAD").stdout.strip()
        delivery = {
            "tested_sha": tested,
            "published_sha": tested,
            "consumer_evidence": ["captured-cycle/allocations.json"],
            "original_operation_evidence": ["captured-cycle/openmath-lanes.json"],
        }
        (run_directory / "delivery.json").write_text(json.dumps(delivery))
        return self.advance(state, "verified")

    def start_repair_assignment(self, issue, holder, closed_run_id=""):
        assignment = f"{issue}:not-ready-allocation-remediation"
        if closed_run_id:
            assignment += f":{closed_run_id}"
        attempted = self.command(
            self.runner,
            "start",
            "--workflow",
            "owner-sdd",
            "--holder",
            holder,
            assignment,
            ok=False,
        )
        if attempted.returncode == 0:
            return json.loads(attempted.stdout), assignment
        diagnostic = attempted.stdout + attempted.stderr
        existing = re.search(r"speckit-flow next ([a-f0-9]+)", diagnostic)
        if existing:
            return (
                json.loads(
                    self.command(
                        self.runner, "next", existing[1], "--holder", holder
                    ).stdout
                ),
                assignment,
            )
        route = f"speckit-flow start --workflow systemic-investigation {assignment}"
        self.assertIn(route, diagnostic)
        return (
            json.loads(
                self.command(
                    self.runner,
                    "start",
                    "--workflow",
                    "systemic-investigation",
                    "--holder",
                    holder,
                    assignment,
                ).stdout
            ),
            assignment,
        )

    def lane_selection(self, identity, fixture_names=NOT_READY):
        cycle = self.advance(self.cycle(identity), "free")
        cycle = self.advance(cycle, "none")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        run_directory = self.workspace / ".specify/workflows/runs" / cycle["run_id"]
        fixtures = Path(__file__).resolve().parent / "fixtures/openmath-not-ready"
        for name in fixture_names:
            shutil.copy2(fixtures / name, run_directory / name.removeprefix("leaf-"))
        return cycle, run_directory

    def select_not_ready(self, identity, fixture_names=NOT_READY, stalled=True):
        cycle, _ = self.lane_selection(identity, fixture_names)
        if stalled:
            cycle = self.advance(cycle, "stalled")
            self.assertIn("select-lane", cycle["current_step_id"], cycle)
        cycle = self.advance(cycle, "not_ready")
        self.assertIn("route-allocation-refusal", cycle["current_step_id"], cycle)
        return cycle

    def finish_completed_refusal(self, cycle, completed, issue, holder):
        self.assertEqual(completed["execution_state"], "completed", completed)
        self.assertNotIn("advance_command", completed, completed)
        state = json.loads(
            (
                self.workspace
                / ".specify/workflows/runs"
                / completed["run_id"]
                / "state.json"
            ).read_text()
        )
        steps = state["step_results"]
        if steps.get("diagnosis-delivery", {}).get("status") == "completed":
            cycle = self.advance(cycle, "dependency_wait")
            self.assertIn("record-pause-dependency", cycle["current_step_id"], cycle)
            self.assertIn("diagnosis.json", cycle["gate"]["message"], cycle)
            cycle = self.advance(cycle, "recorded")
            return cycle, completed["run_id"]
        self.assertEqual(steps["check-delivery"]["status"], "completed", steps)
        repaired, assignment = self.start_repair_assignment(
            issue, holder, completed["run_id"]
        )
        self.assertEqual(repaired["execution_state"], "ready", repaired)
        self.assertEqual(repaired["occurrence_id"], "intake", repaired)
        self.assertNotEqual(repaired["run_id"], completed["run_id"], repaired)
        repeated, _ = self.start_repair_assignment(issue, holder, completed["run_id"])
        self.assertEqual(repeated["run_id"], repaired["run_id"], repeated)
        self.assertEqual(repeated["occurrence_id"], "intake", repeated)
        cycle = self.advance(cycle, "sent")
        return cycle, assignment

    def test_snapshot_includes_connected_projects_without_chats(self):
        source = Path(__file__).resolve().parents[1] / "openmath-lanes"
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
        snapshot = json.loads(self.command(source).stdout)
        self.assertEqual(set(snapshot), set(repositories))
        self.assertEqual(
            snapshot["dzackgarza/sage"]["chats"][0]["chat"], "chat-2fbb27da64"
        )
        self.assertEqual(snapshot["dzackgarza/sage"]["lanes"], {".": []})
        for repo, chats in repositories.items():
            if not chats:
                self.assertEqual(snapshot[repo]["chats"], [])
                self.assertIsNone(snapshot[repo]["lanes"])

    def test_operation_fit_failure_routes_to_environment_owner_without_worker_disk_gate(
        self,
    ):
        fit = self.cycle("cycle:operation-fit")
        self.assertEqual(fit["current_step_id"], "capacity", fit)
        self.assertEqual(
            fit["gate"]["options"], ["free", "full", "reject"], fit["gate"]
        )
        self.assertNotIn("80%", fit["gate"]["message"], fit["gate"])
        self.assertIn("environment owner", fit["gate"]["message"], fit["gate"])
        self.assertIn("required bytes", fit["gate"]["message"], fit["gate"])
        coordinate = (
            Path(__file__).resolve().parents[2]
            / "spec-kit/workflows/coordinate-workstream.yml"
        ).read_text()
        self.assertIn("environment_failure", coordinate, coordinate)
        self.assertNotIn("low_disk", coordinate, coordinate)
        fit = self.advance(fit, "free")
        self.assertEqual(fit["current_step_id"], "disk-repair", fit)
        fit = self.advance(fit, "sent")
        self.assertIn("select-lane", fit["current_step_id"], fit)
        self.assertIn("operation does not fit", fit["gate"]["message"], fit["gate"])
        fit = self.advance(fit, "blocked")
        self.assertIn("route-dependency", fit["current_step_id"], fit)
        self.assertIn("environment owner", fit["gate"]["message"], fit["gate"])
        self.assertIn("required_bytes", fit["gate"]["message"], fit["gate"])
        fit = self.advance(fit, "recorded")
        self.assertIn("select-lane", fit["current_step_id"], fit)
        fit = self.advance(fit, "author_idle")
        self.assertIn("resume-author", fit["current_step_id"], fit)

    def test_filtered_states_take_native_reconciliation_actions(self):
        cycle = self.cycle("cycle:filtered")
        cycle = self.advance(cycle, "full")
        cycle = self.advance(cycle, "none")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        select_options = cycle["gate"]["options"]
        self.assertEqual(
            select_options,
            [
                "no_index",
                "review_pending",
                "review_failed",
                "author_idle",
                "engine_failed",
                "unsettled",
                "tree_error",
                "not_ready",
                "task_ready",
                "stuck",
                "exhausted",
                "retired_workflow",
                "blocked",
                "stalled",
                "owner_paused",
                "active_writer",
                "dependency_wait",
                "settled",
                "reject",
            ],
            cycle["gate"],
        )
        self.assertIn("review_issued", cycle["gate"]["message"], cycle["gate"])
        self.assertIn(
            "allocations.json starts", cycle["gate"]["message"], cycle["gate"]
        )
        actions = [
            ("review_failed", "start-review", "sent"),
            ("author_idle", "resume-author", "sent"),
            ("engine_failed", "repair-engine", "sent"),
            ("unsettled", "return-to-planning", "recorded"),
            ("tree_error", "repair-tree", "repaired"),
            ("not_ready", "route-allocation-refusal", "sent"),
            ("no_index", "publish-index", "sent"),
            ("stuck", "start-task", "sent"),
            ("exhausted", "start-task", "sent"),
            ("retired_workflow", "start-task", "sent"),
            ("blocked", "route-dependency", "recorded"),
        ]
        for choice, step, result in actions:
            with self.subTest(choice=choice):
                cycle = self.advance(cycle, choice)
                self.assertIn(step, cycle["current_step_id"], cycle)
                cycle = self.advance(cycle, result)
                self.assertIn("select-lane", cycle["current_step_id"], cycle)
        cycle = self.advance(cycle, "stalled")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        cycle = self.advance(cycle, "settled")
        self.assertEqual(cycle["status"], "completed", cycle)

    def completion_evidence(self, cycle, reason, retained):
        original = "printf '%s\\n' 'Allocation refusal from 'CYCLE': 'REASON'. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.'"
        retained_template = "printf '%s\\n' 'Retained completion evidence: 'EVIDENCE'. The original cycle and reason remain the original allocation record.'"
        message = cycle["gate"]["message"]
        self.assertIn(original, message, cycle)
        self.assertIn(retained_template, message, cycle)
        rendered = original.replace("CYCLE", shlex.quote(cycle["run_id"])).replace(
            "REASON", shlex.quote(reason)
        )
        rendered += " && " + retained_template.replace(
            "EVIDENCE", shlex.quote(retained)
        )
        printed = self.command("bash", "-c", rendered).stdout
        expected = (
            f"Allocation refusal from {cycle['run_id']}: {reason}. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.\n"
            f"Retained completion evidence: {retained}. The original cycle and reason remain the original allocation record.\n"
        )
        self.assertEqual(printed, expected, (rendered, printed, expected))

    def hold_lane(self, run_directory, started, chat_state):
        rows = [
            row
            for entries in json.loads(
                self.command(self.runner, "lanes").stdout
            ).values()
            for row in entries
            if row["run_id"] == started["run_id"]
        ]
        self.assertEqual(len(rows), 1, rows)
        fleet = json.loads((run_directory / "openmath-lanes.json").read_text())
        fleet[REPOSITORY]["chats"][0]["state"] = chat_state
        fleet[REPOSITORY]["lanes"]["."] = [
            {
                "feature": "",
                "handed": 1,
                "holder": HOLDER,
                "run_id": started["run_id"],
                "state": "paused",
                "status": "paused",
                "step": started["current_step_id"],
                "updated": rows[0]["updated"],
                "work_unit": started["work_unit"],
                "workflow": "systemic-investigation",
            }
        ]
        (run_directory / "openmath-lanes.json").write_text(json.dumps(fleet))

    def captured_reason(self, fixture, repository):
        fixtures = Path(__file__).resolve().parent / "fixtures/openmath-not-ready"
        return json.loads((fixtures / fixture).read_text())[repository]["reason"]

    def test_not_ready_without_a_hold_routes_to_one_systemic_investigation(self):
        assignment = f"{ISSUE}:not-ready-allocation-remediation"
        cycle = self.select_not_ready("cycle:not-ready-remediation")
        message = cycle["gate"]["message"]
        self.assertIn(
            "cd ~/repo && speckit-flow start --workflow owner-sdd --holder CHAT ISSUE:not-ready-allocation-remediation",
            message,
            cycle,
        )
        self.assertIn("no `held_by`", message, cycle)
        self.assertIn("next cycle", message, cycle)
        self.assertIn("execution_state", message, cycle)
        self.assertIn("dependency_wait", message, cycle)
        self.assertIn("diagnosis.json", message, cycle)
        self.assertIn("delivery.json", message, cycle)
        original = "printf '%s\\n' 'Allocation refusal from 'CYCLE': 'REASON'. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.'"
        self.assertIn(original, message, cycle)
        run_directory = self.workspace / ".specify/workflows/runs" / cycle["run_id"]
        allocation = json.loads((run_directory / "allocations.json").read_text())
        captured_reason = allocation[REPOSITORY]["reason"]
        for reason in (captured_reason, "planner doesn't accept this order"):
            rendered = original.replace("CYCLE", shlex.quote(cycle["run_id"])).replace(
                "REASON", shlex.quote(reason)
            )
            printed = self.command("bash", "-c", rendered).stdout
            self.assertEqual(
                printed,
                f"Allocation refusal from {cycle['run_id']}: {reason}. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair.\n",
                (rendered, printed),
            )
        first, _ = self.start_repair_assignment(ISSUE, HOLDER)
        repeated, _ = self.start_repair_assignment(ISSUE, HOLDER)
        self.assertEqual(first["execution_state"], "ready", first)
        self.assertEqual(first["occurrence_id"], "intake", first)
        self.assertEqual(first["work_unit"], assignment, first)
        self.assertEqual(repeated["run_id"], first["run_id"], repeated)
        self.assertEqual(repeated["occurrence_id"], "intake", repeated)
        index = json.loads(self.command(self.runner, "lanes").stdout)
        investigations = [
            row
            for entries in index.values()
            for row in entries
            if row["run_id"] == first["run_id"]
        ]
        self.assertEqual(
            [
                (row["workflow"], row["work_unit"], row["holder"])
                for row in investigations
            ],
            [("systemic-investigation", assignment, HOLDER)],
            investigations,
        )
        cycle = self.advance(cycle, "sent")
        cycle = self.advance(cycle, "settled")
        self.assertEqual(cycle["status"], "completed", cycle)

    def test_not_ready_busy_investigation_holder_gets_no_second_dispatch(self):
        started, _ = self.start_repair_assignment(ISSUE, HOLDER)
        cycle, run_directory = self.lane_selection("cycle:busy-holder")
        self.hold_lane(run_directory, started, "busy")
        cycle = self.advance(cycle, "active_writer")
        self.assertIn("record-pause-active", cycle["current_step_id"], cycle)
        self.assertIn("Send nothing", cycle["gate"]["message"], cycle)
        cycle = self.advance(cycle, "recorded")
        cycle = self.advance(cycle, "settled")
        self.assertEqual(cycle["status"], "completed", cycle)

    def test_not_ready_idle_investigation_holder_resumes_at_intake(self):
        started, _ = self.start_repair_assignment(ISSUE, HOLDER)
        cycle, run_directory = self.lane_selection("cycle:idle-holder")
        self.hold_lane(run_directory, started, "idle")
        cycle = self.advance(cycle, "author_idle")
        self.assertIn("resume-author", cycle["current_step_id"], cycle)
        self.assertIn(
            "cd ~/repo/CHECKOUT && speckit-flow next RUN_ID --holder CHAT",
            cycle["gate"]["message"],
            cycle,
        )
        resumed = json.loads(
            self.command(
                self.runner, "next", started["run_id"], "--holder", HOLDER
            ).stdout
        )
        self.assertEqual(resumed["run_id"], started["run_id"], resumed)
        self.assertEqual(resumed["occurrence_id"], "intake", resumed)
        cycle = self.advance(cycle, "sent")
        cycle = self.advance(cycle, "settled")
        self.assertEqual(cycle["status"], "completed", cycle)

    def test_not_ready_after_a_verified_repair_starts_the_next_owner_run(self):
        started, _ = self.start_repair_assignment(ISSUE, HOLDER)
        verified = self.complete_investigation(started, True)
        self.assertEqual(verified["execution_state"], "completed", verified)
        cycle = self.select_not_ready("cycle:verified-complete", stalled=False)
        gate = cycle
        closed, _ = self.start_repair_assignment(ISSUE, HOLDER)
        self.assertEqual(closed["run_id"], started["run_id"], closed)
        cycle, counter_assignment = self.finish_completed_refusal(
            cycle, closed, ISSUE, HOLDER
        )
        self.assertIn(closed["run_id"], counter_assignment)
        retained = f".specify/workflows/runs/{closed['run_id']}/delivery.json"
        self.completion_evidence(
            gate, self.captured_reason("allocations.json", REPOSITORY), retained
        )

    def test_not_ready_after_diagnosis_only_records_the_dependency_wait(self):
        started, _ = self.start_repair_assignment(LEAF_ISSUE, HOLDER)
        diagnosis = self.complete_investigation(started, False)
        self.assertEqual(diagnosis["execution_state"], "completed", diagnosis)
        cycle = self.select_not_ready(
            "cycle:diagnosis-complete", LEAF_NOT_READY, stalled=False
        )
        gate = cycle
        closed, _ = self.start_repair_assignment(LEAF_ISSUE, HOLDER)
        cycle, diagnosis_run = self.finish_completed_refusal(
            cycle, closed, LEAF_ISSUE, HOLDER
        )
        self.assertEqual(diagnosis_run, diagnosis["run_id"])
        retained = f".specify/workflows/runs/{diagnosis_run}/diagnosis.json"
        self.completion_evidence(
            gate,
            self.captured_reason(
                "leaf-allocations.json", "dzackgarza/lean-cas-dsl-leaf-contracts"
            ),
            retained,
        )
        self.assertFalse(
            (
                self.workspace
                / ".specify/workflows/runs"
                / f"{LEAF_ISSUE}:not-ready-allocation-remediation:{diagnosis_run}"
            ).exists()
        )

    def test_a_retired_lane_with_no_ready_allocation_returns_to_planning_once(self):
        cycle = self.cycle("cycle:retired-not-ready")
        cycle = self.advance(cycle, "full")
        cycle = self.advance(cycle, "none")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        selection = cycle["gate"]["message"]
        self.assertIn(
            "retired_workflow: the entry's state is retired_workflow and either",
            selection,
            cycle["gate"],
        )
        self.assertIn("has no comment that names the run", selection, cycle["gate"])
        cycle = self.advance(cycle, "retired_workflow")
        self.assertIn("start-task-retired", cycle["current_step_id"], cycle)
        self.assertEqual(
            cycle["gate"]["options"], ["sent", "planning", "reject"], cycle["gate"]
        )
        self.assertIn("no retry", cycle["gate"]["message"], cycle["gate"])
        cycle = self.advance(cycle, "planning")
        self.assertIn("return-retired-to-planning", cycle["current_step_id"], cycle)
        self.assertEqual(
            cycle["gate"]["options"], ["recorded", "reject"], cycle["gate"]
        )
        message = cycle["gate"]["message"]
        self.assertIn("owning issue", message, cycle["gate"])
        self.assertIn("planning authority", message, cycle["gate"])
        self.assertIn("Start nothing for this task", message, cycle["gate"])
        cycle = self.advance(cycle, "recorded")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        cycle = self.advance(cycle, "settled")
        self.assertEqual(cycle["status"], "completed", cycle)
        evidence = json.loads(
            (
                self.workspace
                / ".specify/workflows/runs"
                / cycle["run_id"]
                / "state.json"
            ).read_text()
        )["step_results"]["cycle-action-evidence"]["output"]["data"]
        self.assertEqual(evidence["actions"], ["return-retired-to-planning"], evidence)

    def test_cycle_requires_concrete_action_before_pause(self):
        cycle = self.cycle("cycle:pause-guard")
        cycle = self.advance(cycle, "full")
        cycle = self.advance(cycle, "none")
        refused = self.command(
            self.runner,
            "advance",
            cycle["run_id"],
            cycle["occurrence_id"],
            "none_due",
            ok=False,
        )
        self.assertNotEqual(refused.returncode, 0, refused.stdout + refused.stderr)
        settled = self.command(
            self.runner,
            "advance",
            cycle["run_id"],
            cycle["occurrence_id"],
            "settled",
            ok=False,
        )
        self.assertNotEqual(settled.returncode, 0, settled.stdout + settled.stderr)
        state = json.loads(
            (
                self.workspace
                / ".specify/workflows/runs"
                / cycle["run_id"]
                / "state.json"
            ).read_text()
        )
        self.assertEqual(state["status"], "failed", state)
        acted = self.cycle("cycle:pause-after-action")
        acted = self.advance(acted, "full")
        acted = self.advance(acted, "none")
        acted = self.advance(acted, "author_idle")
        self.assertIn("resume-author", acted["current_step_id"], acted)
        acted = self.advance(acted, "sent")
        acted = self.advance(acted, "owner_paused")
        self.assertIn("record-pause", acted["current_step_id"], acted)
        acted = self.advance(acted, "recorded")
        acted = self.advance(acted, "active_writer")
        self.assertIn("record-pause", acted["current_step_id"], acted)
        acted = self.advance(acted, "recorded")
        acted = self.advance(acted, "settled")
        self.assertEqual(acted["status"], "completed", acted)

    def test_ordinary_write_at_forty_gib_is_not_capacity_blocked(self):
        cycle = self.cycle("cycle:forty-gib")
        self.assertEqual(cycle["current_step_id"], "capacity", cycle)
        self.assertEqual(
            cycle["gate"]["options"], ["free", "full", "reject"], cycle["gate"]
        )
        self.assertNotIn("80%", cycle["gate"]["message"], cycle["gate"])
        cycle = self.advance(cycle, "free")
        cycle = self.advance(cycle, "none")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)
        self.assertIn("task_ready", cycle["gate"]["options"], cycle["gate"])
        cycle = self.advance(cycle, "task_ready")
        self.assertIn("start-task", cycle["current_step_id"], cycle)

    def test_a_cycle_with_capacity_starts_the_daily_disk_passes_then_selects_lanes_and_takes_no_blocker(
        self,
    ):
        full = self.advance(self.cycle("cycle:full"), "full")
        self.assertEqual(full["current_step_id"], "disk-repair", full)
        full = self.advance(full, "none")
        self.assertIn("select-lane", full["current_step_id"], full)
        refused = self.command(
            self.runner,
            "block",
            full["run_id"],
            full["occurrence_id"],
            "One lane failed.",
            ok=False,
        )
        self.assertIn(
            "A cycle has no blocker of its own", refused.stderr + refused.stdout
        )
        full = self.advance(full, "owner_paused")
        self.assertIn("record-pause", full["current_step_id"], full)
        full = self.advance(full, "recorded")
        self.assertIn("select-lane", full["current_step_id"], full)
        full = self.advance(full, "settled")
        self.assertEqual(full["status"], "completed", full)

    def test_a_broken_issue_tree_is_repaired_on_this_host_by_the_itree_maintenance_procedure(
        self,
    ):
        cycle = self.advance(self.advance(self.cycle("cycle:tree"), "free"), "none")
        cycle = self.advance(cycle, "tree_error")
        self.assertIn("repair-tree", cycle["current_step_id"], cycle)
        self.assertIn("itree help maintenance", cycle["gate"]["message"], cycle["gate"])
        self.assertIn("Send nothing to a chat", cycle["gate"]["message"], cycle["gate"])
        cycle = self.advance(cycle, "repaired")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)

    def test_a_new_session_starting_a_cycle_replaces_the_open_cycle_and_reads_the_lanes_again(
        self,
    ):
        first = self.advance(self.cycle("openmath-cycle:20261210T103603Z"), "free")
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
        self.assertEqual(second["current_step_id"], "agents", second)
        followed = json.loads(self.command(self.runner, "next", first["run_id"]).stdout)
        self.assertEqual(followed["run_id"], second["run_id"], followed)


    def held_recovery(self, identity, updated=None):
        status = self.workspace / "bin/openmath-status"
        if not status.exists():
            status.parent.mkdir(exist_ok=True)
            status.write_text(
                "#!/usr/bin/env python3\nimport json, sys\nargs = sys.argv[1:]\n"
                "if args == ['meter']:\n    print(json.dumps({'rows': [{'pct_used': 10}]}))\n"
                "elif args == ['vm', 'agents', '--json']:\n    print('[]')\n"
                "elif args == ['vm', 'resources', '--json']:\n    print(json.dumps({'disk': {'available_bytes': 10 ** 12}}))\n"
                "else:\n    sys.exit(f'unexpected provider request {args}')\n"
            )
            status.chmod(0o755)
            self.env["PATH"] = str(status.parent) + os.pathsep + self.env["PATH"]
        cycle, run_directory = self.lane_selection(identity)
        fleet = json.loads((run_directory / "openmath-lanes.json").read_text())
        lane, = fleet[REPOSITORY]["lanes"][".scratch/wt248-native-recovery"]
        if updated:
            lane["updated"] = updated
        (run_directory / "openmath-lanes.json").write_text(json.dumps(fleet))
        hold = {key: lane[key] for key in ("run_id", "state", "holder", "work_unit")}
        hold["checkout"] = ".scratch/wt248-native-recovery"
        (run_directory / "allocations.json").write_text(json.dumps({
            REPOSITORY: {"state": "not_ready", "issue": "https://github.com/" + ISSUE.replace("#", "/issues/"),
                         "reason": "held", "held_by": [hold]}}))
        cycle = self.advance(cycle, "settled")
        self.assertIn("recover", cycle["current_step_id"], cycle)
        state = json.loads((run_directory / "state.json").read_text())
        held, = state["step_results"]["inspect-holds"]["output"]["data"]["holds"]
        return cycle, run_directory, held

    def propose(self, run_directory, held, action, attachment, **extra):
        attachments = run_directory / "attachments"
        attachments.mkdir(exist_ok=True)
        path = attachments / (held["run_id"] + ".md")
        path.write_text(attachment)
        row = {
            "return": "chat-704c0dbcae latest turn",
            "source": "reviews/bffa6e447a7e46288d05a372507a8f04 has no receipt.json",
            "consumer": "await-result-review",
            "cause": "review",
            "owner": HOLDER,
            "action": action,
            "corrections": [],
            "send": True,
            "attachment_file": str(path),
            **extra,
        }
        (run_directory / "returns.json").write_text(json.dumps({held["run_id"]: row}))
        return path

    def test_a_delivery_receipt_does_not_discharge_a_remedy_the_holder_never_took_up(self):
        action = "Attach the frozen packet's review receipt to await-result-review"
        cycle, run_directory, held = self.held_recovery("cycle:receipt-1")
        self.assertIsNone(held["since_delivery"], held)
        first = "# Current action\n\n" + action + "\n"
        self.propose(run_directory, held, action, first)
        cycle = self.advance(cycle, "prepared")
        self.assertIn("dispatch", cycle["current_step_id"], cycle)
        state = json.loads((run_directory / "state.json").read_text())
        approved = state["step_results"]["check-dispatch"]["output"]["data"]
        digest = approved["rows"][held["run_id"]]["attachment"]
        (run_directory / "receipts.json").write_text(json.dumps({held["run_id"]: {
            "chat": approved["target_refs"][held["run_id"]], "outcome": "delivered",
            "message_id": "oc_first", "attachment_sha256": digest}}))
        delivered = self.advance(cycle, "intervened")
        state = json.loads((run_directory / "state.json").read_text())
        recorded = state["step_results"]["check-returns"]["output"]["data"][held["run_id"]]
        self.assertEqual(recorded["delivered_state"], {"step": held["step"], "updated": held["updated"]}, recorded)
        self.assertEqual(recorded["last_sent"], action, recorded)

        # The holder's native run did not move after the delivery: the receipt is transport only.
        cycle, run_directory, held = self.held_recovery("cycle:receipt-2")
        self.assertEqual(held["since_delivery"], "unchanged", held)
        self.assertEqual(held["attempted_attachments"], [digest], held)
        self.propose(run_directory, held, action, first, effect="The holder received the remedy")
        refused = self.command(self.runner, "advance", cycle["run_id"], cycle["occurrence_id"], "prepared", ok=False)
        self.assertIn("Repeated attachment for " + held["run_id"], refused.stdout + refused.stderr)

        # The same remedy in a corrected attachment is not a repeated intervention.
        cycle, run_directory, held = self.held_recovery("cycle:receipt-3")
        corrected = "# Current action\n\n" + action + "\n\n# History (superseded)\n\n" + action + "\n"
        self.propose(run_directory, held, action, corrected, effect="No native change after oc_first")
        cycle = self.advance(cycle, "prepared")
        self.assertIn("dispatch", cycle["current_step_id"], cycle)
        state = json.loads((run_directory / "state.json").read_text())
        approved = state["step_results"]["check-dispatch"]["output"]["data"]
        self.assertIn(held["run_id"], approved["targets"], approved)
        (run_directory / "receipts.json").write_text(json.dumps({held["run_id"]: {
            "chat": approved["target_refs"][held["run_id"]], "outcome": "delivered",
            "message_id": "oc_corrected", "attachment_sha256": digest}}))
        refused = self.command(self.runner, "advance", cycle["run_id"], cycle["occurrence_id"], "intervened", ok=False)
        self.assertIn("readback is not the approved attachment", refused.stdout + refused.stderr)

        # Once the native run moves after a delivery, the same remedy is a repeat whatever its attachment.
        cycle, run_directory, held = self.held_recovery("cycle:receipt-4", updated="2026-12-10T12:00:00+00:00")
        self.assertEqual(held["since_delivery"], "changed", held)
        self.propose(run_directory, held, action, "# Current action\n\nAgain\n", effect="Moved",
                     reconciliation="oc_corrected was never confirmed")
        refused = self.command(self.runner, "advance", cycle["run_id"], cycle["occurrence_id"], "prepared", ok=False)
        self.assertIn("Repeated intervention for " + held["run_id"], refused.stdout + refused.stderr)

if __name__ == "__main__":
    unittest.main()
