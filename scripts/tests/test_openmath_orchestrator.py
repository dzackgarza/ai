import hashlib
import json
import os
import shlex
import shutil
import subprocess
import tempfile
import unittest
from datetime import UTC, datetime
from pathlib import Path

FIXTURES = Path(__file__).resolve().parent / "fixtures"
CYCLES = FIXTURES / "openmath-cycles"
NOT_READY = FIXTURES / "openmath-not-ready"
REPOSITORY = "dzackgarza/lean-categories"
ISSUE_URL = "https://github.com/dzackgarza/lean-categories/issues/30"
HOLDER = "chat-c58301bdbe"
SETTLED_KINDS = {"send", "recover", "new", "start", "work", "wait"}

FAKE_STATUS = """#!/usr/bin/env python3
import json, os, shutil, sys
from pathlib import Path
fake = Path(os.environ["OPENMATH_FAKE"])
resources = json.loads((fake / "resources.json").read_text())
args = sys.argv[1:]
def record(row):
    with (fake / "calls.jsonl").open("a") as calls:
        calls.write(json.dumps(row) + "\\n")
def ref(target):
    name, chat = target.split("/", 1)
    fleet = json.loads((fake / "openmath-lanes.json").read_text())
    for repository, project in fleet.items():
        if repository.split("/", 1)[1] == name:
            for row in project["chats"]:
                if row["chat"] == chat:
                    return row.get("ref") or {"session": chat}
    return {"session": chat}
if args == ["meter"]:
    print(json.dumps(resources["meter"]))
elif args == ["vm", "agents", "--json"]:
    runs = Path(".specify/workflows/runs")
    fresh = [path for path in runs.iterdir() if not (path / "openmath-lanes.json").exists()]
    for name in ("openmath-lanes.json", "allocations.json") if fresh else ():
        shutil.copy2(fake / name, max(fresh, key=lambda path: path.stat().st_mtime_ns) / name)
    print(json.dumps([{"chat": chat, "archived": chat in resources.get("archived", [])} for chat in resources["agents"]]))
elif args == ["vm", "resources", "--json"]:
    print(json.dumps({"disk": resources["disk"]}))
elif args[:1] == ["stop"]:
    record({"op": "stop", "chat": args[1]})
    print("Stop: https://os.openmathmodel.org/app/t/o-83ee936b-2fce-4b8e-8fe3-47a0d304034f/p-9fcb4ed7f4b64e008de2ee29a7197bf4/chat-62d10a01d5")
elif args[:3] == ["say", "--if-idle", "--json"]:
    record({"op": "say", "target": args[3], "text": args[4]})
    count = sum(1 for _ in (fake / "calls.jsonl").open())
    print(json.dumps({"chat": ref(args[3]), "outcome": "delivered", "message_id": f"oc_{count}"}))
elif args[:2] == ["files", "put"]:
    record({"op": "put", "args": args[2:]})
    if (fake / "refuse-put").exists():
        sys.exit((fake / "refuse-put").read_text())
    path = Path(args[4])
    if path.is_absolute() or ".." in path.parts or not path.parts:
        sys.exit(f"{path} is not a path beneath the repository.")
    destination = Path.home() / "repo" / path
    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(args[3], destination)
elif args[:2] == ["files", "get"]:
    text = (Path.home() / "repo" / args[3]).read_text() + ((fake / "corrupt").read_text() if (fake / "corrupt").exists() else "")
    Path(args[args.index("--output") + 1]).write_text(text)
elif args[:1] == ["new"]:
    record({"op": "new", "args": args[1:]})
elif args[:2] == ["queue", "withdraw"]:
    record({"op": "withdraw", "args": args[2:]})
else:
    sys.exit(f"unexpected provider request {args}")
"""

FAKE_GH = """#!/usr/bin/env python3
import json, os, sys
from pathlib import Path
fake = Path(os.environ["OPENMATH_FAKE"])
args = sys.argv[1:]
with (fake / "calls.jsonl").open("a") as calls:
    calls.write(json.dumps({"op": "gh", "args": args}) + "\\n")
filed = fake / "filed-issue"
if args[:2] == ["api", "repos/dzackgarza/ai/issues"]:
    filed.write_text("https://github.com/dzackgarza/ai/issues/900")
    print(filed.read_text())
elif args[:4] == ["api", "-X", "GET", "search/issues"] and filed.exists():
    print(filed.read_text())
"""


def fixture(name):
    directory = CYCLES / name
    return {
        "openmath-lanes.json": json.loads(
            (directory / "openmath-lanes.json").read_text()
        ),
        "allocations.json": json.loads((directory / "allocations.json").read_text()),
        "resources": json.loads((directory / "resources.json").read_text()),
    }


def not_ready(measured=True):
    fleet = json.loads((NOT_READY / "openmath-lanes.json").read_text())
    fleet[REPOSITORY]["disk"] = (
        {"time": datetime.now(UTC).isoformat(timespec="seconds")} if measured else None
    )
    return {
        "openmath-lanes.json": fleet,
        "allocations.json": json.loads((NOT_READY / "allocations.json").read_text()),
        "resources": {
            "meter": {"rows": [{"pct_used": 10}]},
            "agents": [],
            "disk": {"available_bytes": 10**12},
        },
    }


def blocked_lane(run_id, workflow, work_unit, **fields):
    return {
        "block": "The run needs a prerequisite that it cannot produce.",
        "handed": 0,
        "run_id": run_id,
        "state": "blocked",
        "status": "paused",
        "step": "execute-task",
        "updated": "2026-12-17T08:00:00+00:00",
        "work_unit": work_unit,
        "workflow": workflow,
        **fields,
    }


def held_fleet(*lanes, repository=REPOSITORY, issue=ISSUE_URL, checkout="."):
    data = not_ready()
    project = data["openmath-lanes.json"].pop(REPOSITORY)
    project["lanes"] = {checkout: list(lanes)}
    data["openmath-lanes.json"] = {repository: project}
    data["allocations.json"] = {
        repository: {
            "state": "not_ready",
            "issue": issue,
            "reason": "an open run holds the feature",
            "held_by": [{"run_id": lanes[0]["run_id"]}],
        }
    }
    return data


def default_answer(question):
    kind = question["type"]
    if kind == "bool":
        return question["id"].endswith((":current", ":fits"))
    if kind == "enum":
        return (
            question["options"][-1]
            if question["id"].endswith(":reviewer")
            else question["options"][0]
        )
    if kind == "locator":
        return ISSUE_URL
    if question["id"].endswith(":writes"):
        return question["id"].split(":")[0] + ".lean"
    return "reviewer-model"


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
            "openmath-disk-due",
        ):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        for name in ("openmath-orchestrator.yml", "openmath-cycle.py"):
            shutil.copy2(
                source / "spec-kit/workflows" / name, shared / "spec-kit/workflows"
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
        self.fake = home / "fake"
        bin_directory = home / "bin"
        self.fake.mkdir()
        bin_directory.mkdir()
        for name, text in (("openmath-status", FAKE_STATUS), ("gh", FAKE_GH)):
            (bin_directory / name).write_text(text)
            (bin_directory / name).chmod(0o755)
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
            "OPENMATH_FAKE": str(self.fake),
            "PATH": str(bin_directory) + os.pathsep + os.environ["PATH"],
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

    def run_directory(self, state):
        return self.workspace / ".specify/workflows/runs" / state["run_id"]

    def read(self, state, name):
        return json.loads((self.run_directory(state) / name).read_text())

    def calls(self):
        path = self.fake / "calls.jsonl"
        return (
            [json.loads(line) for line in path.read_text().splitlines()]
            if path.exists()
            else []
        )

    def start(self, identity, data, ok=True):
        for name in ("openmath-lanes.json", "allocations.json"):
            (self.fake / name).write_text(json.dumps(data[name]))
        (self.fake / "resources.json").write_text(json.dumps(data["resources"]))
        return self.command(
            self.runner, "start", "--workflow", "openmath-orchestrator", identity, ok=ok
        )

    def collect(self, identity, data):
        return json.loads(self.start(identity, data).stdout)

    def answer(self, state, questions, name, answers):
        chosen = {}
        for question in questions:
            when = question.get("when")
            if when and chosen.get(when["question"], {}).get("value") not in when.get(
                "in", [when.get("value")]
            ):
                continue
            value = answers.get(question["id"], default_answer(question))
            chosen[question["id"]] = {"value": value, "evidence": "fixture reading"}
        target = self.run_directory(state) / name
        groups = {}
        for question in questions:
            key = question["id"]
            if key in chosen:
                group = question["subject"].split()[0].replace("/", "_")
                groups.setdefault(group, {})[key] = chosen[key]
        if len(groups) > 1:
            directory = target.with_suffix(".d")
            directory.mkdir()
            for group, batch in groups.items():
                (directory / f"{group}.json").write_text(json.dumps(batch))
        else:
            target.write_text(json.dumps(chosen))
        result = self.advance(state, "answered")
        self.assertEqual(json.loads(target.read_text()), chosen)
        return result

    def decide(self, identity, data, answers=None):
        state = self.collect(identity, data)
        questions = self.read(state, "questions.json")
        if questions:
            self.assertEqual(state["current_step_id"], "answer", state)
            self.assertEqual(
                state["gate"]["options"], ["answered", "reject"], state["gate"]
            )
            state = self.answer(state, questions, "answers.json", answers or {})
        return state, self.read(state, "plan.json")

    def act(self, state, work=None):
        self.assertEqual(state["current_step_id"], "act", state)
        self.command("bash", self.run_directory(state) / "actions.sh")
        if work is not None:
            (self.run_directory(state) / "work.json").write_text(json.dumps(work))
        return self.advance(state, "acted")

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

    def test_filtered_states_take_native_reconciliation_actions(self):
        state = self.collect("cycle:630ee5f7", fixture("630ee5f7"))
        question_rows = self.read(state, "questions.json")
        state = self.answer(
            state, question_rows, "answers.json", {"850a0fdf:resolved": True}
        )
        plan = self.read(state, "plan.json")
        facts = self.read(state, "facts.json")
        self.assertEqual(
            {lane["key"] for lane in facts["lanes"]} - set(plan["decisions"]), set()
        )
        for key, decision in plan["decisions"].items():
            self.assertIn(decision["kind"], SETTLED_KINDS, (key, decision))
        questions = {row["id"] for row in question_rows}
        for absent in ("47fb4afd", "7042b59e", "72819f3f"):
            self.assertIn(absent + ":current", questions)
        maintenance = plan["decisions"]["88dc43e2"]
        self.assertEqual(maintenance["wait"]["kind"], "prerequisite", maintenance)
        retirement = "dzackgarza/sage:prerequisite:environment:vm-disk:20261216T1337"
        self.assertEqual(plan["decisions"][retirement]["attempt"], 1)
        for fragment in (
            "88dc43e2",
            "dzackgarza/sage",
            "checkout .",
            "state exhausted",
            "step floor-not-met-failure",
            "retires it or names its successor",
        ):
            self.assertIn(fragment, plan["decisions"][retirement]["line"])
        issued = plan["decisions"]["e5bbd6a5"]
        self.assertEqual(issued["state"], "review_issued", issued)
        self.assertEqual(issued["kind"], "send", issued)
        self.assertIn(
            "{ speckit-flow receive e5bbd6a5 || speckit-flow next e5bbd6a5 --holder ",
            issued["command"],
        )
        self.assertNotIn("e5bbd6a5", plan["recover"])
        self.assertEqual(plan["decisions"]["850a0fdf"]["kind"], "recover")
        state = self.act(state)
        sends = [call["target"] for call in self.calls() if call["op"] == "say"]
        self.assertEqual(len(sends), len(set(sends)), sends)
        executed = self.read(state, "state.json")["step_results"]["check-actions"][
            "output"
        ]["data"]
        self.assertEqual(len(executed["executed"]), len(plan["commands"]), executed)
        self.assertEqual(state["current_step_id"], "recover", state)
        holds = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        self.assertEqual({hold["run_id"] for hold in holds}, set(plan["recover"]))
        self.assertIn(
            "sage/" + plan["decisions"][retirement]["chat"],
            [call["target"] for call in self.calls() if call["op"] == "say"],
        )
        _, plan = self.decide("cycle:630ee5f7-followed", fixture("630ee5f7"))
        waiting = plan["decisions"]["88dc43e2"]
        self.assertEqual(waiting["wait"]["kind"], "prerequisite", waiting)
        self.assertEqual(plan["decisions"][retirement]["attempt"], 2)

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
            updated="2026-12-19T06:15:20+00:00",
        )
        for repository_busy in (False, True):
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
                state, plan = self.decide(
                    f"cycle:stuck-holderless-{str(repository_busy).lower()}", data
                )
                decision = plan["decisions"][lane["run_id"]]
                self.assertEqual(decision["kind"], "recover", decision)
                self.assertEqual(decision["pick"], "idle", decision)
                self.assertEqual(decision["chat"], chats[0]["chat"], decision)
                self.assertEqual(plan["recover"], [lane["run_id"]], plan)
                self.assertEqual(plan["commands"], [], plan["commands"])
                if not repository_busy:
                    continue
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
                self.assertIn(
                    f"cd ~/repo/.workers/50 && speckit-flow next {lane['run_id']} --holder {chats[0]['chat']} && cat",
                    sent["text"],
                )

    def test_every_idle_holder_gets_its_next_step_in_the_same_cycle(self):
        lanes = ("05306e39", "d78df40b", "d83af3d9")
        separate = {
            **{f"{run}:writes": f"Statement/{run}.lean" for run in lanes},
            **{f"{run}:resolved": True for run in lanes},
        }
        _, plan = self.decide("cycle:disjoint", fixture("630ee5f7"), separate)
        for run in lanes:
            self.assertEqual(
                plan["decisions"][run]["kind"], "recover", plan["decisions"][run]
            )
        self.assertEqual(len({plan["decisions"][run]["chat"] for run in lanes}), 3)
        shared = {**separate, "d83af3d9:writes": "Statement/d78df40b.lean"}
        _, plan = self.decide("cycle:shared", fixture("630ee5f7"), shared)
        kinds = sorted(
            plan["decisions"][run]["kind"] for run in ("d78df40b", "d83af3d9")
        )
        self.assertEqual(kinds, ["recover", "wait"], plan["decisions"])
        waiting = next(
            plan["decisions"][run]
            for run in ("d78df40b", "d83af3d9")
            if plan["decisions"][run]["kind"] == "wait"
        )
        self.assertEqual(waiting["wait"]["kind"], "writer", waiting)

    def test_a_lane_that_waited_for_its_chat_is_served_first_in_the_next_cycle(self):
        _, plan = self.decide("cycle:first", fixture("630ee5f7"))
        pair = ("8967458e", "b5b62390")
        served = [
            run for run in pair if plan["decisions"][run]["kind"] in {"send", "recover"}
        ]
        waited = [run for run in pair if plan["decisions"][run]["kind"] == "wait"]
        self.assertEqual((len(served), len(waited)), (1, 1), plan["decisions"])
        self.assertEqual(plan["decisions"][waited[0]]["wait"]["kind"], "chat_used")
        _, plan = self.decide("cycle:second", fixture("630ee5f7"))
        self.assertIn(
            plan["decisions"][waited[0]]["kind"],
            {"send", "recover"},
            plan["decisions"][waited[0]],
        )
        self.assertEqual(
            plan["decisions"][served[0]]["kind"], "wait", plan["decisions"][served[0]]
        )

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
        state, plan = self.decide("cycle:fit", fixture("630ee5f7"), answers)
        routed = plan["decisions"]["369f4aca"]
        self.assertEqual(routed["wait"]["kind"], "prerequisite", routed)
        owner = plan["decisions"][
            "dzackgarza/new-qual-site:prerequisite:environment:specs/200-reader-facing-editorial"
        ]
        self.assertIn("disk-repair owner", owner["line"])
        self.assertIn("lake build needs 60 GiB", owner["line"])
        self.assertEqual(plan["work"], [], plan["work"])

    def test_ordinary_write_at_forty_gib_is_not_capacity_blocked(self):
        data = not_ready()
        data["resources"]["disk"] = {
            "available_bytes": 40 * 2**30,
            "total_bytes": 265 * 2**30,
        }
        data["allocations.json"][REPOSITORY] = {
            "state": "ready",
            "issue": ISSUE_URL,
            "action": "start",
        }
        state, plan = self.decide(
            "cycle:forty-gib", data, {"b5b62390:writes": "A.lean"}
        )
        self.assertEqual(self.read(state, "facts.json")["capacity"], "free")
        start = plan["decisions"]["repository:" + REPOSITORY]
        self.assertEqual(start["kind"], "start", start)
        self.assertIn("speckit-flow allocate --lanes", start["command"])

    def test_a_retired_lane_with_no_ready_allocation_starts_its_planning_owner_once(
        self,
    ):
        identity = "prerequisite:planning:specs/200-reader-facing-editorial"
        start = "dzackgarza/new-qual-site:" + identity
        state, plan = self.decide("cycle:retired", fixture("630ee5f7"))
        retired = plan["decisions"]["1a658aad"]
        self.assertEqual(retired["wait"]["kind"], "prerequisite", retired)
        self.assertIn("planning authority", plan["decisions"][start]["line"])
        for run in ("1a658aad", "b970f582", "dd68f28e"):
            self.assertIn(run, plan["decisions"][start]["line"])
        self.act(state, {})
        self.assertEqual([call for call in self.calls() if call["op"] == "gh"], [])
        data = fixture("630ee5f7")
        data["openmath-lanes.json"]["dzackgarza/new-qual-site"]["lanes"]["."].append(
            {
                "handed": 0,
                "holder": "chat-3727902290",
                "run_id": "7a7a7a7a",
                "state": "paused",
                "status": "paused",
                "step": "intake",
                "updated": "2026-12-18T09:00:00+00:00",
                "work_unit": identity,
                "workflow": "systemic-investigation",
            }
        )
        state, plan = self.decide("cycle:retired-again", data)
        retired = plan["decisions"]["1a658aad"]
        self.assertEqual(retired["wait"]["kind"], "prerequisite", retired)
        self.assertIn("7a7a7a7a", retired["wait"]["evidence"])
        self.assertNotIn(start, plan["decisions"])

    def test_an_agent_owned_prerequisite_starts_its_owner_and_later_cycles_follow_uptake(
        self,
    ):
        feature = "specs/010-source-owner"
        identity = "prerequisite:source-authority:" + feature
        first, second = "chat-c58301bdbe", "chat-704c0dbcae"
        operation = "Complete T006, T007 and T011 of feature 010 with independent source acceptance"
        answers = {
            "14bb1eab:resolved": False,
            "14bb1eab:owner": "source-authority",
            "14bb1eab:operation": operation,
        }

        def fleet(*helpers):
            data = not_ready()
            blocked = {
                "block": "The source owner must complete T006, T007 and T011.",
                "feature": feature,
                "handed": 0,
                "run_id": "14bb1eab",
                "state": "blocked",
                "status": "paused",
                "step": "execute-task",
                "tasks": "T001",
                "updated": "2026-12-17T08:00:00+00:00",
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
        self.act(state)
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
            "updated": "2026-12-18T09:00:00+00:00",
            "work_unit": identity,
            "workflow": "systemic-investigation",
        }
        _, plan = self.decide("cycle:prerequisite-2", fleet(helper), answers)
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

        _, plan = self.decide("cycle:prerequisite-3", fleet(), answers)
        again = plan["decisions"][f"{REPOSITORY}:{identity}"]
        self.assertEqual((again["kind"], again["chat"]), ("send", second), again)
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

    def test_full_fleet_reuses_live_agents_for_ready_and_prerequisite_work(self):
        feature = "specs/010-source-owner"
        data = held_fleet(
            blocked_lane("14bb1eab", "research-task", feature + ":T001", feature=feature)
        )
        data["allocations.json"][REPOSITORY] = {
            "state": "ready",
            "issue": ISSUE_URL,
            "action": "start",
        }
        project = data["openmath-lanes.json"][REPOSITORY]
        project["chats"] = [
            {"chat": chat, "state": "idle", "queued": []}
            for chat in ("chat-stopped", "chat-live-a", "chat-live-b")
        ]
        live = ["lean-categories/chat-live-a", "lean-categories/chat-live-b"]
        data["resources"]["agents"] = live + [
            f"other/chat-{index:02d}" for index in range(28)
        ]
        _, plan = self.decide("cycle:live-reuse", data)
        ready = "repository:" + REPOSITORY
        owner = f"{REPOSITORY}:prerequisite:environment:{feature}"
        self.assertEqual(
            {key: plan["decisions"][key]["kind"] for key in (ready, owner)},
            {ready: "start", owner: "send"},
        )
        self.assertCountEqual(plan["used"], live)
        self.assertCountEqual([row["id"] for row in plan["commands"]], [ready, owner])

        data["resources"]["meter"]["rows"][0]["pct_used"] = 100
        _, limited = self.decide("cycle:live-quota", data)
        self.assertEqual(limited["commands"], [])
        for key in (ready, owner):
            self.assertEqual(limited["decisions"][key]["wait"]["kind"], "quota")

    def test_maintenance_only_reserves_room_for_a_stopped_chat(self):
        script = self.runner.parents[1] / "spec-kit/workflows/openmath-cycle.py"
        disk = "lean-categories/disk"
        allocation = f"repository:{REPOSITORY}"
        for count, live, limited, expected in (
            (30, {"disk", "work"}, False, ["maintenance", allocation]),
            (30, {"work"}, False, [allocation]),
            (29, {"disk"}, False, ["maintenance", allocation]),
            (29, set(), False, ["maintenance"]),
            (29, {"disk", "work"}, True, []),
        ):
            with self.subTest(count=count, live=live, limited=limited):
                run = Path(self.enterContext(tempfile.TemporaryDirectory(dir=self.workspace)))
                facts = {
                    "limited": limited,
                    "agents": [f"lean-categories/{chat}" for chat in live]
                    + [f"other/{i}" for i in range(count - len(live))],
                    "lanes": [],
                    "repositories": {
                        REPOSITORY: {
                            "allocation": "ready",
                            "started": False,
                            "chats": [
                                {"chat": name, "state": "idle", "queued": []}
                                for name in ("disk", "work")
                            ],
                        }
                    },
                    "maintenance": {
                        "resume": None,
                        "candidates": [{"target": disk, "line": "disk pass"}],
                    },
                }
                (run / "facts.json").write_text(json.dumps(facts))
                self.command("python3", script, "decide", run)
                plan = json.loads((run / "plan.json").read_text())
                self.assertEqual([row["id"] for row in plan["commands"]], expected)
                self.assertEqual(len(plan["used"]), len(expected))
                self.assertLessEqual(len(set(facts["agents"]) | set(plan["used"])), 30)
                if allocation in expected:
                    self.assertEqual(plan["decisions"][allocation]["chat"], "work")
                for key in {"maintenance", allocation} - set(expected):
                    self.assertEqual(plan["decisions"][key]["kind"], "wait")

    def test_recovery_spends_the_last_slot_once_and_reuses_live_chats(self):
        script = self.runner.parents[1] / "spec-kit/workflows/openmath-cycle.py"
        for count, limited, expected in (
            (29, False, {"cold1", "live"}),
            (30, False, {"live"}),
            (29, True, set()),
        ):
            with self.subTest(count=count, limited=limited):
                run = Path(self.enterContext(tempfile.TemporaryDirectory(dir=self.workspace)))
                holds = [
                    dict(
                        repository=REPOSITORY, checkout=".", holder=name, run_id=name,
                        step="execute", state="paused", maintenance=False,
                        prior=None, pending=False, corrections=[],
                    )
                    for name in ("cold1", "cold2", "live")
                ]
                resources = {
                    "agents": ["lean-categories/live"]
                    + [f"other/{i}" for i in range(count - 1)],
                    "disk": {"available_bytes": 1000000},
                }
                data = {"holds": holds, "resources": resources}
                steps = {"inspect-holds": {"output": {"data": data}}}
                (run / "state.json").write_text(json.dumps({"step_results": steps}))
                (run / "facts.json").write_text(json.dumps({"limited": limited}))
                self.command("python3", script, "holds", run)
                questions = json.loads((run / "recover-questions.json").read_text())
                answers = {
                    q["id"]: {"value": default_answer(q), "evidence": ISSUE_URL}
                    for q in questions if "when" not in q
                }
                (run / "recover-answers.json").write_text(json.dumps(answers))
                self.command("python3", script, "compose", run)
                rows = json.loads((run / "returns.json").read_text())
                self.assertEqual({k for k, v in rows.items() if v.get("send")}, expected)
                for key in {"cold1", "cold2", "live"} - expected:
                    self.assertEqual(rows[key]["wait"]["kind"], "quota" if limited else "agents")

    def test_wait_decisions_do_not_emit_commands(self):
        feature = "specs/010-source-owner"
        identity = "prerequisite:environment:" + feature
        prerequisite = f"{REPOSITORY}:{identity}"
        repository = "repository:" + REPOSITORY
        data = held_fleet(
            blocked_lane(
                "14bb1eab", "research-task", feature + ":T001", feature=feature
            )
        )
        data["allocations.json"][REPOSITORY] = {
            "state": "ready",
            "issue": ISSUE_URL,
            "action": "start",
        }
        data["resources"]["agents"] = [
            f"chat-capacity-{index:02d}" for index in range(30)
        ]
        state, plan = self.decide("cycle:wait-command-filter-full", data)
        waits = {
            key: (decision["kind"], decision["wait"]["kind"])
            for key, decision in plan["decisions"].items()
        }
        self.assertEqual(
            waits,
            {
                "14bb1eab": ("wait", "prerequisite"),
                repository: ("wait", "capacity"),
                prerequisite: ("wait", "capacity"),
            },
            waits,
        )
        self.assertEqual(plan["commands"], [], plan["commands"])
        actions = self.run_directory(state) / "actions.sh"
        expected_actions = (
            "\n".join(
                [
                    "set -u",
                    "cd " + shlex.quote(str(self.workspace)),
                    "mkdir -p "
                    + shlex.quote(
                        str(
                            (self.run_directory(state) / "receipts").relative_to(
                                self.workspace
                            )
                        )
                    ),
                ]
            )
            + "\n"
        )
        self.assertEqual(actions.read_text(), expected_actions)
        self.command("bash", actions)
        self.assertEqual(self.calls(), [], self.calls())
        self.assertEqual(
            json.loads((self.fake / "allocations.json").read_text()),
            data["allocations.json"],
        )

        data["resources"]["agents"] = []
        free_state, free_plan = self.decide("cycle:wait-command-filter-free", data)
        self.assertEqual(
            {key: decision["kind"] for key, decision in free_plan["decisions"].items()},
            {
                "14bb1eab": "wait",
                repository: "start",
                prerequisite: "send",
            },
            free_plan["decisions"],
        )
        commands = {row["id"]: row["command"] for row in free_plan["commands"]}
        self.assertEqual(set(commands), {repository, prerequisite})
        start = free_plan["decisions"][repository]
        snapshot = self.run_directory(free_state) / "openmath-lanes.json"
        target = "lean-categories/" + start["chat"]
        expected_start = (
            'line="$(speckit-flow allocate --lanes '
            + shlex.quote(str(snapshot.relative_to(self.workspace)))
            + f" {REPOSITORY} --holder {start['chat']})"
            + '" && openmath-status say --if-idle --json '
            + target
            + ' "$line"'
        )
        self.assertEqual(commands[repository], expected_start)
        send = free_plan["decisions"][prerequisite]
        expected_send = shlex.join(
            [
                "openmath-status",
                "say",
                "--if-idle",
                "--json",
                "lean-categories/" + send["chat"],
                send["line"].replace("@CHAT@", send["chat"]),
            ]
        )
        self.assertEqual(commands[prerequisite], expected_send)

    def test_a_prerequisite_with_no_free_idle_chat_starts_in_a_new_chat(self):
        feature = "specs/010-source-owner"
        identity = "prerequisite:source-authority:" + feature
        data = held_fleet(
            blocked_lane(
                "14bb1eab", "research-task", feature + ":T001", feature=feature
            )
        )
        for chat in data["openmath-lanes.json"][REPOSITORY]["chats"]:
            chat["state"] = "busy"
        state, plan = self.decide(
            "cycle:prerequisite-new-chat",
            data,
            {"14bb1eab:owner": "source-authority"},
        )
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        started = plan["decisions"][f"{REPOSITORY}:{identity}"]
        self.assertEqual((started["kind"], started["attempt"]), ("new", 1), started)
        self.assertTrue(
            started["command"].startswith(
                "openmath-status new lean-categories --text "
            ),
            started,
        )
        self.assertIn(
            "speckit-flow start --workflow systemic-investigation " + identity,
            started["command"],
        )
        self.assertNotIn("--holder", started["command"])
        self.assertNotIn("--model", started["command"])
        self.act(state)
        self.assertEqual(
            [(call["op"], call["args"][0]) for call in self.calls()],
            [("new", "lean-categories")],
        )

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
        state = self.recover(state, held, available=False)
        self.assertFalse(any(c["op"] == "say" for c in self.calls()))
        self.assertEqual(self.read(state, "returns.json")["14bb1eab"]["wait"]["kind"], "dependency")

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
        _, plan = self.decide("cycle:research-unmet", data)
        self.assertEqual(plan["recover"], [], plan["recover"])
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:{feature}"]
        self.assertEqual(started["kind"], "send", started)
        met = {"14bb1eab:resolved": True}
        state, plan = self.decide("cycle:research-met", data, met)
        self.assertEqual(plan["recover"], ["14bb1eab"], plan["recover"])
        state = self.recover(state, self.held(state))
        self.assertEqual(state["status"], "completed", state)
        waited = self.read(state, "state.json")["step_results"]["check-returns"]
        self.assertEqual(
            waited["output"]["data"]["14bb1eab"]["wait"]["kind"], "dependency", waited
        )
        data["allocations.json"][REPOSITORY]["state"] = "tree_error"
        state, _ = self.decide("cycle:research-met-again", data, met)
        self.assertEqual(state["current_step_id"], "recover", state)
        state = self.recover(state, self.held(state), available=True)
        (sent,) = [call for call in self.calls() if call["op"] == "say"]
        self.assertEqual(sent["target"], "lean-categories/" + HOLDER, sent)
        self.assertIn("speckit-flow next 14bb1eab", sent["text"])
        self.assertEqual(state["current_step_id"], "host-work")
        self.assertFalse((self.run_directory(state) / "work.json").exists())

    def held(self, state):
        (held,) = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        return held

    def test_a_blocked_disk_repair_run_gets_its_prerequisite_owner_and_its_retest(self):
        data = held_fleet(
            blocked_lane("5a5a5a5a", "disk-repair", "vm-disk:A", holder="chat-gone"),
            blocked_lane("6b6b6b6b", "disk-repair", "vm-disk:B", holder=HOLDER),
        )
        state, plan = self.decide("cycle:disk-prerequisite", data)
        self.assertEqual(plan["recover"], [], plan["recover"])
        for run, unit in (("5a5a5a5a", "vm-disk:A"), ("6b6b6b6b", "vm-disk:B")):
            lane = plan["decisions"][run]
            self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
            started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:{unit}"]
            self.assertEqual(started["kind"], "send", started)
            self.assertIn(
                "speckit-flow start --workflow systemic-investigation --holder",
                started["command"],
            )
            self.assertIn(run, started["command"])
        state, plan = self.decide(
            "cycle:disk-met",
            data,
            {"5a5a5a5a:resolved": True, "6b6b6b6b:resolved": True},
        )
        self.assertEqual(plan["recover"], ["6b6b6b6b"], plan["recover"])
        retest = plan["decisions"]["5a5a5a5a"]
        self.assertEqual(retest["kind"], "send", retest)
        self.assertIn(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/."
            " && speckit-flow next 5a5a5a5a --holder " + retest["chat"],
            retest["command"],
        )
        self.assertIn("Recheck the original blocked operation", retest["command"])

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

    def test_not_ready_after_diagnosis_only_records_the_dependency_wait(self):
        line = self.remediation("diagnosis-completed")
        self.assertEqual(line["wait"]["kind"], "dependency")
        self.assertIn("dzackgarza/ai#158", line["wait"]["evidence"])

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

    def test_a_pending_review_without_an_idle_holder_starts_its_reviewer(self):
        data = not_ready()
        lane = data["openmath-lanes.json"][REPOSITORY]["lanes"][
            ".scratch/wt248-native-recovery"
        ][0]
        lane.update(state="review_pending", holder="chat-gone", request="reviews/r1")
        _, plan = self.decide(
            "cycle:review-chosen", data, {"b5b62390:reviewer": HOLDER}
        )
        chosen = plan["decisions"]["b5b62390"]
        self.assertIn(
            "openmath-status say --if-idle --json lean-categories/" + HOLDER,
            chosen["command"],
        )
        self.assertIn("--workflow review --holder " + HOLDER, chosen["command"])
        _, plan = self.decide(
            "cycle:review-new",
            data,
            {"b5b62390:reviewer": "new", "b5b62390:model": "reviewer-model"},
        )
        created = plan["decisions"]["b5b62390"]
        self.assertTrue(
            created["command"].startswith(
                "openmath-status new lean-categories --model reviewer-model"
            ),
            created,
        )

    def test_cycle_requires_concrete_action_before_pause(self):
        data = not_ready()
        data["openmath-lanes.json"][REPOSITORY]["lanes"] = {}
        data["allocations.json"][REPOSITORY] = {
            "state": "not_ready",
            "reason": "held",
            "held_by": [{"run_id": "x"}],
        }
        refused = self.start("cycle:pause-guard", data, ok=False)
        self.assertIn("no concrete native action", refused.stdout + refused.stderr)
        runs = self.workspace / ".specify/workflows/runs"
        state = json.loads(
            max(
                runs.glob("*/state.json"), key=lambda path: path.stat().st_mtime_ns
            ).read_text()
        )
        self.assertEqual(state["status"], "failed", state)
        state, plan = self.decide("cycle:pause-after-action", not_ready())
        self.assertEqual(plan["decisions"]["b5b62390"]["kind"], "recover")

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
                    "updated": "2026-12-17T08:00:00+00:00",
                }
            ]
        }
        state, plan = self.decide("cycle:disk-resume", data)
        resume = plan["decisions"]["maintenance"]
        self.assertEqual(resume["kind"], "send", resume)
        self.assertEqual(resume["chat"], "lean-categories/" + HOLDER, resume)
        self.assertIn(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/wt"
            " && speckit-flow next 9c9c9c9c --holder " + HOLDER,
            resume["command"],
        )
        self.assertEqual(
            self.read(state, "maintenance.json"), {"chat": "lean-categories/" + HOLDER}
        )

    def test_the_daily_disk_pass_goes_to_one_free_chat_and_archived_agents_stop(self):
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
        self.assertIn(
            "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/.scratch/wt248-native-recovery && speckit-flow start --workflow disk-repair --holder chat-c58301bdbe",
            disk["command"],
        )
        self.assertEqual(
            self.read(state, "maintenance.json"),
            {"chat": "lean-categories/chat-c58301bdbe"},
        )
        remediation = plan["decisions"]["repository:" + REPOSITORY]
        self.assertEqual(remediation["wait"]["kind"], "chat_used", remediation)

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

    def held_recovery(
        self, identity, updated=None, checkout=".scratch/wt248-native-recovery"
    ):
        data = not_ready()
        lanes = data["openmath-lanes.json"][REPOSITORY]["lanes"]
        lanes[checkout] = lanes.pop(".scratch/wt248-native-recovery")
        lane = lanes[checkout][0]
        if updated:
            lane["updated"] = updated
        hold = {key: lane[key] for key in ("run_id", "state", "holder", "work_unit")}
        data["allocations.json"][REPOSITORY].update(
            held_by=[dict(hold, checkout=checkout)]
        )
        state, plan = self.decide(identity, data)
        self.assertEqual(plan["recover"], [lane["run_id"]], plan)
        self.assertEqual(state["current_step_id"], "recover", state)
        (held,) = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        return state, held

    def recover(self, state, held, **extra):
        run = held["run_id"]
        answers = {
            run + ":achieved": "status-only",
            run
            + ":source": "reviews/bffa6e447a7e46288d05a372507a8f04 has no receipt.json",
            run + ":consumer": "await-result-review",
            run + ":next": "the frozen packet's review receipt",
            run + ":writes": f".specify/workflows/runs/{run}/receipt.json",
            **{run + ":" + key: value for key, value in extra.items()},
        }
        return self.answer(
            state,
            self.read(state, "recover-questions.json"),
            "recover-answers.json",
            answers,
        )

    def test_sibling_recovery_reaches_only_the_held_checkout(self):
        run = "74dfdb7f"
        checkout = "../work/planner-t005-575c1e8"
        holder = "chat-aca252ded2"
        name = "lean-cas-dsl-leaf-contracts"
        target = f"{name}/{holder}"
        attachment = self.workspace / "action.md"
        attachment.write_text(f"# Current action\n\nRun {run} in {checkout} at intake.\n")
        digest = hashlib.sha256(attachment.read_bytes()).hexdigest()
        hold = dict(
            repository="dzackgarza/" + name,
            checkout=checkout,
            run_id=run,
            holder=holder,
            maintenance=False,
            bind_holder=False,
        )
        approved = dict(
            targets={run: target},
            rows={run: dict(attachment_file=str(attachment), attachment=digest)},
            preparations={},
        )
        steps = {
            "inspect-holds": {"output": {"data": {"holds": [hold]}}},
            "check-dispatch": {"output": {"data": approved}},
        }
        (self.workspace / "state.json").write_text(json.dumps({"step_results": steps}))
        (self.fake / "resources.json").write_text("{}")
        (self.fake / "openmath-lanes.json").write_text("{}")
        script = self.runner.parents[1] / "spec-kit/workflows/openmath-cycle.py"
        result = self.command("python3", script, "dispatch", self.workspace)
        receipt = json.loads((self.workspace / "receipts.json").read_text())[run]
        self.assertEqual(json.loads(result.stdout)["decision"], "intervened", receipt)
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
        self.assertIn(f"{worktree} next {run}\n" + attachment.read_text(), received.stdout)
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
            f"git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/.scratch/wt248-native-recovery && speckit-flow next {held['run_id']} && cat .specify/workflows/runs/{held['run_id']}/recovery.md",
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
            state, held, effect="The native run did not move after the delivery"
        )
        steps = self.read(state, "state.json")["step_results"]
        self.assertIn(
            held["run_id"], steps["check-dispatch"]["output"]["data"]["targets"]
        )
        attachment = (
            self.run_directory(state) / "attachments" / (held["run_id"] + ".md")
        ).read_text()
        self.assertIn("# History (superseded)\n\n## Superseded action", attachment)

    def test_a_remedy_repeated_after_the_native_run_moved_waits_for_the_coordinator(
        self,
    ):
        self.deliver_first()
        state, held = self.held_recovery(
            "cycle:receipt-moved", updated="2026-12-10T12:00:00+00:00"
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
        state = self.recover(state, held)
        steps = self.read(state, "state.json")["step_results"]
        self.assertEqual(steps["dispatch"]["output"]["data"]["decision"], "waiting")
        self.assertEqual(
            steps["check-returns"]["output"]["data"][held["run_id"]]["wait"]["kind"],
            "uncertain",
        )
        self.assertEqual([call for call in self.calls() if call["op"] == "say"], [])

    def test_an_upload_the_service_does_not_confirm_sends_nothing_and_the_cycle_ends(
        self,
    ):
        state, held = self.held_recovery("cycle:upload-refused")
        refusal = "The service did not confirm 1233 bytes at recovery.md."
        (self.fake / "refuse-put").write_text(refusal)
        state = self.recover(state, held)
        self.assertEqual(state["status"], "completed", state)
        steps = self.read(state, "state.json")["step_results"]
        self.assertEqual(steps["dispatch"]["output"]["data"]["decision"], "waiting")
        wait = steps["check-returns"]["output"]["data"][held["run_id"]]["wait"]
        self.assertEqual(wait["kind"], "uncertain", wait)
        self.assertIn(refusal, wait["evidence"])
        self.assertEqual([call for call in self.calls() if call["op"] == "say"], [])

    def test_a_dispatch_failure_that_repeats_ends_the_cycle_routed_to_one_filed_issue(
        self,
    ):
        refusal = "The service did not confirm 1233 bytes at recovery.md."
        (self.fake / "refuse-put").write_text(refusal)
        state, held = self.held_recovery("cycle:refused-1")
        state = self.recover(state, held)
        first = self.read(state, "state.json")["step_results"]["check-returns"][
            "output"
        ]["data"][held["run_id"]]["wait"]
        self.assertNotIn("filed", first)
        self.assertEqual([call for call in self.calls() if call["op"] == "gh"], [])
        for cycle in ("cycle:refused-2", "cycle:refused-3"):
            state, held = self.held_recovery(cycle)
            state = self.recover(state, held, reconciliation="upload refused")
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
