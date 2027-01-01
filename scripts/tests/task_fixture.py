import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

import clerk_fixture

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow"
NEXT_UNIT_REFUSAL = (
    r"no matching valid commission admits owner-sdd for {issue}\. "
    r"The commission of run [0-9a-f]+ does not admit it: it assigns another feature or other tasks\. .*"
    r"Continue with speckit-flow start --workflow systemic-investigation {issue}\."
)


def task_document(issue, rows, *, feature="001-fixture", budget=2):
    plan = clerk_fixture.fixture(
        "document", Path(feature).name, str(issue),
        body=json.dumps(dict(rows=rows, budget=budget)),
    )
    return json.dumps(plan) + "\n"


def change_plan(document, *, feature=None, issue=None, budget=None, **changes):
    plan = json.loads(document)
    if feature is not None:
        plan["feature"] = Path(feature).name
    if issue is not None:
        plan["issue"] = f"dzackgarza/fixture#{issue}"
    if budget is not None:
        for unit in plan["units"]:
            unit["budget_hours"] = budget
    plan.update(changes)
    return json.dumps(plan) + "\n"


def with_milestone(document, budget=2):
    return change_plan(document, budget=budget)


def insert_tasks(document, unit, members, *, before=None):
    plan = json.loads(document)
    added = json.loads(task_document(1, members, feature=plan["feature"]))
    items = added["tasks"]
    group = added["units"][0]
    group["id"] = str(unit)
    group["task_ids"] = [item["id"] for item in items]
    group["paths"] = list(dict.fromkeys(path for part in added["units"] for path in part["paths"]))
    units = plan["units"]
    tasks = plan["tasks"]
    position = next((i for i, u in enumerate(units) if before in u["task_ids"]), len(units))
    offset = next((i for i, t in enumerate(tasks) if t["id"] == before), len(tasks))
    units.insert(position, group)
    tasks[offset:offset] = items
    return json.dumps(plan) + "\n"


def delivery(feature, unit, tasks, run="fixture"):
    return (f"Deliver {unit}\n\nSpec-Kit-Feature: {feature}\nSpec-Kit-Unit: {unit}\n"
            f"Spec-Kit-Tasks: {','.join(tasks)}\nSpec-Kit-Run: {run}\n"
            "Spec-Kit-Step: git-commit-execute")


def write_commit(run, message, paths=(), **fields):
    (run / "commit-message.json").write_text(json.dumps(dict(message=message, **fields)))
    (run / "commit-paths.json").write_text(json.dumps(list(paths)))


def fixture_commission(*, investigation_run, issue, workflow, checkout, route, feature=None, tasks=(), delivery):
    return clerk_fixture.fixture("commission", body=json.dumps(locals(), default=str))


_sample = clerk_fixture.fixture("work", "tasks")
TASKS = json.dumps(_sample["tasks"]) + "\n"
TO_EXECUTE = tuple(_sample["results"])


class TaskFixture(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="task-bound-commits-")
        self.addCleanup(temp.cleanup)
        self.workspace = Path(temp.name) / "work"
        self.hosted = Path(temp.name) / "hosted.git"
        self.register = Path(tempfile.mkdtemp(prefix="c-")) / "c"
        self.addCleanup(shutil.rmtree, self.register.parent)
        self.definitions = self.register / "definitions"
        settings = clerk_fixture.fixture("project", temp.name, self.register, REPOSITORY)
        self.env = {**os.environ, **settings["set"]}
        for key in settings["unset"]:
            self.env.pop(key, None)
        self._investigation_ids = {}

    def _work(self, *args, **options):
        return clerk_fixture.fixture("work", *args, workspace=self.workspace, env=self.env, body=json.dumps(options))

    def git(self, *args):
        return subprocess.run(
            ["git", *args],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()

    def flow(self, *args):
        result = subprocess.run(
            [clerk_fixture.BINARY, "exercise", *args],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=120,
        )
        return result, json.loads(result.stdout) if result.stdout.strip().startswith(
            "{"
        ) else None

    def _investigate(self, *args, **options):
        info = self._work(*args, investigations=self._investigation_ids, **options)
        self._investigation_ids[info["identity"]] = info["id"]
        return info

    def to_execute(self, identity, route_results):
        return self._investigate("execute", identity, *route_results)["state"]

    def step_error(self, run):
        results = json.loads((run / "state.json").read_text())["step_results"]
        return results["git-commit-execute"]["output"]["stderr"]

    def specify(self, feature):
        self._work("specify", feature)

    def native_run(self, feature, repository=REPOSITORY, **overrides):
        definitions = self.definitions if repository == REPOSITORY else repository / "spec-kit/workflows"
        info = self._investigate("native", definitions / "owner-sdd.yml", feature, overrides=overrides)
        return self.workspace / ".specify/workflows/runs" / info["run"]

    def issue_for_feature(self, feature):
        return self._work("issue", feature)

    def commission(
        self,
        issue,
        workflow="owner-sdd",
        feature=None,
        tasks=(),
        route=None,
        investigation_identity=None,
    ):
        info = self._investigate(
            "authorize", issue=issue, workflow=workflow, feature=feature, tasks=tasks, route=route,
            investigation_identity=investigation_identity,
        )
        return info["id"], info["sealed"]

    def ready_tasks(self, feature):
        return clerk_fixture.fixture("ready", feature, workspace=self.workspace)

    def investigations_in_order(self, later, earlier):
        self._investigation_ids = self._work("ordered", later, earlier)

    def commission_for_feature(self, feature, workflow="owner-sdd", tasks=None):
        return self.commission(None, workflow=workflow, feature=feature, tasks=tasks)

    def land(self, run, feature, task, verdict):
        self._work("land", run.name, feature, task, verdict)

    def owners(self):
        return self._work("owners", self.hosted)

    def plan_unscoped_feature(self, feature, rows, *, budget=None):
        return self.workspace / self._work("plan", feature, rows=rows, budget=budget)

    def refused_bind(self, run):
        return self._work("refused", run.name)

    def issue_run(self, feature, issue, tasks):
        info = self._investigate("issue-run", self.definitions / "owner-sdd.yml", issue, feature=feature, tasks=tasks)
        run = self.workspace / ".specify/workflows/runs" / info["run"]
        bound = subprocess.CompletedProcess(info["args"], info["code"], info["stdout"], info["stderr"])
        return run, bound, json.loads(bound.stdout) if bound.stdout.strip().startswith("{") else None

    def reach_execute_after(self, run, verdicts):
        self._work("reach", run.name, *verdicts)
