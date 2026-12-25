"""What the tests of the orchestration cycle share: fixtures, the fake commands and a workspace."""

import json
import os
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
    count = sum(1 for _ in (fake / "calls.jsonl").open())
    project = json.loads((fake / "openmath-lanes.json").read_text())[args[1]]
    print(json.dumps({"chat": {**project["chats"][0]["ref"], "session": f"chat-new-{count}"},
                      "outcome": "delivered", "message_id": f"oc_{count}"}))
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


class OrchestratorCase(unittest.TestCase):
    """One cycle workspace with its fake provider and fake GitHub."""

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

    def assert_stalled(self, state):
        """A cycle in which every lane only waits ends in a failure that says so."""
        self.assertEqual(state["current_step_id"], "cycle-action-evidence", state)
        self.assertIn("Stalled cycle", state["failure_output"]["stderr"], state)

    def stall(self, identity, data):
        state = json.loads(self.start(identity, data, ok=False).stdout)
        self.assert_stalled(state)
        return self.read(state, "plan.json")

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

    def acted(self, state):
        """The cycle has run each planned command itself, without an agent at a gate."""
        receipts = self.run_directory(state) / "receipts"
        for row in self.read(state, "plan.json")["commands"]:
            name = row["id"].replace("/", "_").replace(":", "_")
            self.assertTrue((receipts / f"{name}.json.exit").is_file(), row["id"])
        self.assertIn("check-actions", self.read(state, "state.json")["step_results"])

    def held(self, state):
        (held,) = self.read(state, "state.json")["step_results"]["inspect-holds"][
            "output"
        ]["data"]["holds"]
        return held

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
