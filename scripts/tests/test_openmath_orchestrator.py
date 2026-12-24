import hashlib
import json
import os
import shlex
import shutil
import subprocess
import tempfile
import unittest
from datetime import UTC, datetime, timedelta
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
if args == ["status", "--json"]:
    fleet = json.loads((fake / "openmath-lanes.json").read_text())
    print(json.dumps([dict(repository={"repository": name}, ref=c["ref"], queue=c["queued"],
                           state="Idle" if c["state"] == "idle" else "Busy", active_swarms=[], live=True)
                      for name, project in fleet.items() for c in project["chats"]]))
elif args == ["meter"]:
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
elif args[:2] == ["files", "get"] and args[3] == ".specify/workflows/lanes.json":
    fleet = json.loads((fake / "openmath-lanes.json").read_text())
    Path(args[args.index("--output") + 1]).write_text(json.dumps(fleet[args[2]]["lanes"]))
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


DEAD = "2026-12-17T08:00:00+00:00"


def recent(hours=1):
    return (datetime.now(UTC) - timedelta(hours=hours)).isoformat(timespec="seconds")


UPDATED = recent()


def blocked_lane(run_id, workflow, work_unit, **fields):
    return {
        "block": "The run needs a prerequisite that it cannot produce.",
        "handed": 0,
        "run_id": run_id,
        "state": "blocked",
        "status": "paused",
        "step": "execute-task",
        "updated": recent(),
        "work_unit": work_unit,
        "workflow": workflow,
        **fields,
    }


def native_head(lane, issue=ISSUE_URL):
    return {"issue": issue, "feature": lane.get("feature") or "", "task": lane.get("tasks") or "",
            "artifact": "", "run_ids": [lane["run_id"]]}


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
            "head": native_head(lanes[0], issue),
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
            "openmath-disk-due",
        ):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        self.runner.rename(self.runner.with_name("native-driver"))
        self.runner.write_text(
            '#!/usr/bin/env python3\nimport json, os, sys\nfrom pathlib import Path\n'
            'if sys.argv[1:3] == ["allocate", "--check"]:\n'
            '    actual = Path(os.environ["OPENMATH_FAKE"]) / "allocations.json"\n'
            '    snapshot = Path(sys.argv[4]).parent / "allocations.json"\n'
            '    key = sys.argv[-1]\n'
            '    sys.exit(json.loads(actual.read_text())[key] != json.loads(snapshot.read_text())[key])\n'
            'os.execv(Path(__file__).with_name("native-driver"), sys.argv)\n'
        )
        self.runner.chmod(0o755)
        shutil.copy2(
            source / "spec-kit/workflows/openmath-orchestrator.yml", shared / "spec-kit/workflows"
        )
        binary = "spec-kit/workflows/formal/.lake/build/bin"
        (shared / binary).mkdir(parents=True, exist_ok=True)
        if not (shared / binary / "flow").exists():
            (shared / binary / "flow").symlink_to(source / binary / "flow")
        shutil.copy2(source / "spec-kit/workflows/formal/manifest.json", shared / "spec-kit/workflows/formal")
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

    def advance(self, state, result, ok=True):
        return json.loads(
            self.command(
                self.runner, "advance", state["run_id"], state["occurrence_id"], result, ok=ok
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

    def answer(self, state, questions, name, answers, ok=True):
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
        result = self.advance(state, "answered", ok)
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
                state, plan = self.decide(
                    f"cycle:stuck-holderless-{str(repository_busy).lower()}", data
                )
                decision = plan["decisions"][lane["run_id"]]
                if repository_busy:
                    self.assertEqual(decision["kind"], "wait")
                    self.assertEqual(plan["recover"], [])
                    continue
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
        self.act(state, {})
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

        self.act(state)
        state, plan = self.decide("cycle:prerequisite-3", fleet(), answers)
        again = plan["decisions"][f"{REPOSITORY}:{identity}"]
        self.assertEqual((again["kind"], again["chat"]), ("send", first), again)
        self.act(state)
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

    def test_busy_repository_cannot_spawn_a_prerequisite_in_another_chat(self):
        data = held_fleet(blocked_lane("14bb1eab", "research-task", "specs/010-source-owner:T001"))
        for chat in data["openmath-lanes.json"][REPOSITORY]["chats"]:
            chat["state"] = "busy"
        _, plan = self.decide("cycle:prerequisite-busy", data)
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
        state, plan = self.decide("cycle:research-unmet", data)
        self.assertEqual(plan["recover"], [], plan["recover"])
        lane = plan["decisions"]["14bb1eab"]
        self.assertEqual(lane["wait"]["kind"], "prerequisite", lane)
        started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:{feature}:T001"]
        self.assertEqual(started["kind"], "send", started)
        self.act(state)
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

    def held(self, state):
        (held,) = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        return held

    def test_a_blocked_disk_repair_keeps_a_single_producer_and_retests(self):
        data = held_fleet(blocked_lane("6b6b6b6b", "disk-repair", "vm-disk:B", holder=HOLDER))
        data["allocations.json"][REPOSITORY] = {"state": "not_ready", "reason": "no issue"}
        state, plan = self.decide("cycle:disk-prerequisite", data)
        self.assertEqual(plan["recover"], [])
        self.assertEqual(plan["decisions"]["6b6b6b6b"]["wait"]["kind"], "prerequisite")
        started = plan["decisions"][f"{REPOSITORY}:prerequisite:environment:vm-disk:B"]
        self.assertEqual(started["kind"], "send")
        self.assertEqual(started["chat"], HOLDER)
        self.act(state)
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
        self.act(state)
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
        for project in data["openmath-lanes.json"].values():
            for listed in project["lanes"].values():
                for held in listed:
                    held["updated"] = UPDATED
        lane["updated"] = updated or UPDATED
        hold = {key: lane[key] for key in ("run_id", "state", "holder", "work_unit")}
        data["allocations.json"][REPOSITORY].update(
            head=native_head(lane), held_by=[dict(hold, checkout=checkout)]
        )
        state, plan = self.decide(identity, data)
        self.assertEqual(plan["recover"], [lane["run_id"]], plan)
        self.assertEqual(state["current_step_id"], "recover", state)
        (held,) = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        return state, held

    def recover(self, state, held, ok=True, **extra):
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
            ok,
        )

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
