import hashlib
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

import clerk_fixture
from intake_fixture import observe_route

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/git-stage.py"
NEXT_UNIT_REFUSAL = (
    r"no matching valid commission admits owner-sdd for {issue}\. "
    r"The commission of run [0-9a-f]+ does not admit it: it assigns another feature or other tasks\. .*"
    r"Continue with speckit-flow start --workflow systemic-investigation {issue}\."
)
ROUTE_INPUTS = (
    "intake_result",
    "authorization_result",
    "product_ideation_result",
    "interaction_design_result",
    "product_design_review_result",
    "revise_spec_result",
    "specification_review_result",
    "analyze_result",
)
TO_EXECUTE = (
    "analyze",
    "implement",
    "framed",
    "proposed",
    "accepted",
    "retained",
    "aligned",
    "consistent",
)


def task_document(issue, rows):
    lines = [
        f"# Work unit [#{issue}](https://github.com/dzackgarza/fixture/issues/{issue})",
        "<!-- itree-task-document:v1:start -->",
    ]
    for index, (task, mark, path, needs, action, acceptance) in enumerate(rows):
        lines.extend(
            [
                f"### Unit {index + 1}: {task}",
                f"Paths: {path}",
                f'- [{mark}] {task} id = "{task}"',
                f"    order = {index}",
                f"    prerequisites = {json.dumps(needs)}",
                "    requirements = []",
                '    evidence = {"pending":"service exercise"}',
                "    goals = []",
                f"    description = {json.dumps(action)}",
                f"    acceptance = {json.dumps(acceptance)}",
            ]
        )
    return "\n".join([*lines, "<!-- itree-task-document:v1:end -->", ""])


def with_milestone(document, budget="2h"):
    return re.sub(r"(?m)^(Paths: .+)$", rf"\1\nBudget: {budget}", document).replace(
        "### Unit 1:",
        "## Milestone v1.1: Read the files\nDeliverable: The written files\n"
        "Inspect: cat first/a.txt\nAcceptance: just _milestone-one\n### Unit 1:",
        1,
    )


def fixture_commission(
    *,
    investigation_run,
    issue,
    workflow,
    checkout,
    route,
    feature=None,
    tasks=(),
    delivery,
):
    slug = issue.split("#", 1)[0]
    review_run = "deadbeef" if investigation_run != "deadbeef" else "beefdead"
    evidence = [f"{feature or issue} fixture causal evidence"]
    conclusion = {
        "kind": "narrative",
        "premise": f"The {workflow} repair for {issue} is owned by its declared workflow",
        "conclusion": f"Commission {workflow} for {issue}",
    }
    owner = {"kind": "workflow", "locator": f"{feature}/tasks.md" if feature else issue}
    commission = {
        "issue": issue,
        "assignment": {"issue": issue, "feature": feature, "tasks": list(tasks)},
        "admission": {
            "kind": "accepted-independent-assessment",
            "investigation_run": investigation_run,
            "review_run": review_run,
            "review_workflow": "review",
            "review_status": "completed",
            "request_sha256": "0" * 64,
            "conclusion": conclusion,
            "owner": owner,
            "evidence": evidence,
        },
        "conclusion": conclusion,
        "owner": owner,
        "evidence": evidence,
        "repository": slug,
        "checkout": str(checkout),
        "repair_workflow": workflow,
        "route": route,
        "delivery": delivery,
        "original_operation": {
            "operation": ["speckit-flow", "assign", slug],
            "expected_evidence": [f"{issue} assignment"],
        },
        "red_regression": None,
        "enforcement": "pending",
    }
    sha256 = hashlib.sha256(
        json.dumps(commission, sort_keys=True, separators=(",", ":")).encode()
    ).hexdigest()
    return {"commission": commission, "sha256": sha256}


TASKS = task_document(
    1,
    [
        ("T001", " ", "first/**", [], "Write first/a.txt", "Read the first file"),
        ("T002", " ", "second.txt", ["T001"], "Write second.txt", "Read both files"),
    ],
)
SUFFIXED_TASKS = task_document(
    2,
    [
        ("T000b", " ", "first/**", [], "Prepare first/a.txt", "Read the first file"),
        ("T000", " ", "second.txt", ["T000b"], "Write second.txt", "Read both files"),
    ],
)


class TaskFixture(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="task-bound-commits-")
        self.addCleanup(temp.cleanup)
        self.workspace = Path(temp.name) / "work"
        hosted = Path(temp.name) / "hosted.git"
        subprocess.run(
            ["git", "init", "-q", "-b", "main", str(self.workspace)], check=True
        )
        subprocess.run(
            ["git", "init", "-q", "--bare", "-b", "main", str(hosted)], check=True
        )
        transport = Path(temp.name) / "transport"
        transport.write_text(
            '#!/bin/sh\ncase "$*" in\n'
            f"*git-receive-pack*) exec git-receive-pack '{hosted}';;\n"
            f"*) exec git-upload-pack '{hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.hosted = hosted
        self.registers = {}
        self.env = {
            **os.environ,
            "GIT_SSH_COMMAND": str(transport),
            "SPECIFY_INIT_DIR": str(self.workspace),
            "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        self.env.pop("GIT_CONFIG_COUNT", None)
        self.env.pop("SPECKIT_TRIVIAL", None)
        self.env.pop("GIT_INDEX_FILE", None)
        self.env.pop("SPECKIT_GIT_RUN", None)
        self.env.pop("SPECKIT_GIT_STEP", None)
        self.env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
        (self.workspace / ".specify").mkdir()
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
        self.git("config", "core.hooksPath", ".git/hooks")
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        (self.workspace / ".git/info/exclude").write_text(".specify/\n")
        (self.workspace / "specs/001-fixture").mkdir(parents=True)
        (self.workspace / "specs/001-fixture/tasks.md").write_text(TASKS)
        (self.workspace / "specs/002-suffixed").mkdir(parents=True)
        (self.workspace / "specs/002-suffixed/tasks.md").write_text(SUFFIXED_TASKS)
        preparation = self.workspace / "specs/003-preparation"
        preparation.mkdir(parents=True)
        (preparation / "tasks.md").write_text(
            task_document(
                3,
                [
                    (
                        "T001",
                        " ",
                        "source.c\nFocused preparation: just _prepare-focused",
                        [],
                        "Use just test-focused",
                        "Pass within its original 60-second bound",
                    ),
                    (
                        "T002",
                        " ",
                        "other.c\nFocused preparation: just _prepare-other",
                        [],
                        "Prepare the other target",
                        "Read other-prepared",
                    ),
                ],
            )
        )
        (self.workspace / "justfile").write_text(
            'set shell := ["bash", "-euo", "pipefail", "-c"]\n'
            "_prepare-focused:\n    make built\n"
            "_prepare-other:\n    touch other-prepared\n"
            "_prepare-test:\n    make built\n"
            "test-focused:\n    timeout 60s ./built | tee -a assertions\n"
        )
        (self.workspace / "Makefile").write_text(
            "built: source.c\n\tcc source.c -o built\n"
        )
        (self.workspace / "source.c").write_text(
            '#include <stdio.h>\nint main(void) { puts("focused assertion ran"); }\n'
        )
        returned = self.workspace / "specs/004-returned"
        returned.mkdir()
        (returned / "tasks.md").write_text(
            SUFFIXED_TASKS.replace("issues/2", "issues/4")
            .replace("[#2]", "[#4]")
            .replace("- [ ]", "- [x]")
        )
        service = self.workspace / "specs/009-service"
        service.mkdir()
        (service / "tasks.md").write_text(
            task_document(
                8,
                [
                    (
                        "T001",
                        "x",
                        "service/**",
                        [],
                        "Run the service",
                        "A command succeeds",
                    ),
                    (
                        "T003",
                        " ",
                        "hosts/**",
                        ["T001", "dzackgarza/fixture#12:T003"],
                        "Retire old hosts",
                        "Existing callers record commands",
                    ),
                    (
                        "T004",
                        " ",
                        "controls/**",
                        ["T001"],
                        "Expose controls",
                        "A client connects",
                    ),
                ],
            )
        )
        recorder = self.workspace / "specs/010-recording"
        recorder.mkdir()
        (recorder / "tasks.md").write_text(
            task_document(
                12,
                [
                    (
                        "T003",
                        " ",
                        "recording/**",
                        ["dzackgarza/fixture#8:T001"],
                        "Record live operations",
                        "A receipt survives restart",
                    ),
                ],
            )
        )
        self.git("add", "specs", "justfile", "Makefile", "source.c")
        self.git("commit", "-q", "-m", "Plan the fixture feature")
        self.git("push", "-q", "origin", "main")
        hooks = self.workspace / ".git/hooks"
        (hooks / "pre-commit").write_text(
            f"#!/bin/sh\nexec python3 '{HELPER}' guard-commit\n"
        )
        (hooks / "pre-push").write_text(
            f'#!/bin/sh\nrefs=$(mktemp)\ncat > "$refs"\nexec python3 \'{HELPER}\' guard-push "$2" "$refs"\n'
        )
        for hook in ("pre-commit", "pre-push"):
            (hooks / hook).chmod(0o755)
        self.git("config", "speckit.nativeGit", "true")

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
        observe_route(self.workspace, args)
        program = ["speckit-flow"]
        env = self.env
        if args[0] == "advance" and args[1] in self.registers:
            env = {**env, "CLERK_FIXTURE": str(self.registers[args[1]])}
            program = [clerk_fixture.BINARY, "speckit"]
        if args[0] == "advance" and args[-1] in ("accepted", "aligned", "aligned_replan", "approve", "consistent"):
            register = Path(tempfile.mkdtemp(prefix="c-"))
            self.addCleanup(shutil.rmtree, register)
            env = {**env, **clerk_fixture.establish(register / "c")}
            if (self.workspace / ".specify/workflows/runs" / args[1] / "decomposition.md").is_file():
                self.registers[args[1]] = register / "c"
            filed = clerk_fixture.design(
                register / "c", self.workspace, args[1], self.env, **({} if args[-1] == "accepted" else {"text": None})
            )
            self.assertEqual(filed.returncode, 0, filed.stderr)
            program = [clerk_fixture.BINARY, "speckit"]
        result = subprocess.run(
            [*program, *args],
            cwd=self.workspace,
            env=env,
            capture_output=True,
            text=True,
            timeout=120,
        )
        return result, json.loads(result.stdout) if result.stdout.strip().startswith(
            "{"
        ) else None

    def to_execute(self, identity, route_results):
        if identity.startswith("specs/"):
            self.commission_for_feature(identity)
        else:
            self.commission(
                "dzackgarza/fixture#1",
                route={
                    "kind": "start",
                    "workflow": "owner-sdd",
                    "work_unit": "dzackgarza/fixture#1",
                    "feature": None,
                    "tasks": [],
                },
                investigation_identity=identity,
            )
        result, state = self.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        for verdict in route_results:
            result, state = self.flow(
                "advance", state["run_id"], state["occurrence_id"], verdict
            )
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        return state

    def step_error(self, run):
        results = json.loads((run / "state.json").read_text())["step_results"]
        return results["git-commit-execute"]["output"]["stderr"]

    def specify(self, feature):
        """A run that retains the specification needs one at HEAD."""
        paths = [f"{feature}/{name}" for name in ("spec.md", "plan.md")]
        paths = [path for path in paths if not (self.workspace / path).exists()]
        if not paths:
            return
        for path in paths:
            (self.workspace / path).write_text(f"# {path}\n")
        self.git("add", *paths)
        self.git("commit", "-q", "--no-verify", "-m", "Specify the feature", "--", *paths)
        self.git("push", "-q", "--no-verify", "origin", "main")

    def native_run(self, feature, repository=REPOSITORY, **overrides):
        assigned = overrides.get("task_ids")
        self.commission_for_feature(
            feature, tasks=tuple(assigned.split(",")) if assigned else None
        )
        inputs = {
            "work_unit": feature,
            "intake_result": "analyze",
            "authorization_result": "implement",
            "product_ideation_result": "framed",
            "interaction_design_result": "proposed",
            "product_design_review_result": "accepted",
            "revise_spec_result": "retained",
            "specification_review_result": "aligned",
            "analyze_result": "consistent",
            **overrides,
        }
        started = self.workflow_run(repository, inputs)
        self.assertEqual(started.returncode, 0, started.stderr + started.stdout)
        return (
            self.workspace
            / ".specify/workflows/runs"
            / json.loads(started.stdout)["run_id"]
        )

    def workflow_run(self, repository, inputs):
        return subprocess.run(
            [
                "specify",
                "workflow",
                "run",
                str(repository / "spec-kit/workflows/owner-sdd.yml"),
                "--json",
                *[arg for k, v in inputs.items() for arg in ("--input", f"{k}={v}")],
            ],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=30,
        )

    def issue_for_feature(self, feature):
        text = (self.workspace / feature / "tasks.md").read_text()
        match = re.search(r"github\.com/([\w.-]+/[\w.-]+)/issues/([1-9][0-9]*)", text)
        self.assertIsNotNone(match, text[:200])
        return f"{match[1].lower()}#{int(match[2])}"

    def commission(
        self,
        issue,
        workflow="owner-sdd",
        feature=None,
        tasks=(),
        route=None,
        investigation_identity=None,
    ):
        if feature:
            self.specify(feature)
        investigation_identity = investigation_identity or issue
        cache = getattr(self, "_investigation_ids", None)
        if cache is None:
            cache = self._investigation_ids = {}
        if investigation_identity in cache:
            investigation_id = cache[investigation_identity]
        else:
            result, investigation = self.flow(
                "start",
                "--workflow",
                "systemic-investigation",
                investigation_identity,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            investigation_id = investigation["run_id"]
            cache[investigation_identity] = investigation_id
        if route is None:
            route = {
                "kind": "start",
                "workflow": workflow,
                "work_unit": issue,
                "feature": feature,
                "tasks": list(tasks),
            }
        remote = self.git("remote", "get-url", "origin")
        slug_match = re.search(r"github\.com[:/]([\w.-]+/[\w.-]+?)(?:\.git)?$", remote)
        native = self.git("config", "--get", "--bool", "speckit.nativeGit") == "true"
        if (
            slug_match and slug_match[1].lower().startswith("dzackgarza/") and native
        ) or (slug_match and slug_match[1].lower() == "dzackgarza/chat-on-steroids"):
            delivery = {
                "kind": "native-main",
                "remote": "origin",
                "ref": "refs/heads/main",
            }
        else:
            delivery = {"kind": "existing-workflow-delivery", "workflow": workflow}
        sealed = fixture_commission(
            investigation_run=investigation_id,
            issue=issue,
            workflow=workflow,
            checkout=self.workspace.resolve(),
            route=route,
            feature=feature,
            tasks=tasks,
            delivery=delivery,
        )
        directory = self.workspace / ".specify/workflows/runs" / investigation_id
        (directory / "commission.json").write_text(
            json.dumps(sealed, sort_keys=True) + "\n"
        )
        (directory / "invalidation.json").unlink(missing_ok=True)
        return investigation_id, sealed

    def ready_tasks(self, feature):
        documents = {}
        for path in sorted((self.workspace / "specs").glob("*/tasks.md")):
            text = path.read_text()
            match = re.search(
                r"github\.com/([\w.-]+/[\w.-]+)/issues/([1-9][0-9]*)", text
            )
            issue = f"{match[1].lower()}#{int(match[2])}" if match else None
            documents[str(path.parent.relative_to(self.workspace))] = (issue, text)

        def task_marks(text):
            marks = {}
            prerequisites = {}
            current = None
            for line in text.splitlines():
                box = re.match(r"- \[([ xX])\] \**(T\d+[a-z]?)\b", line)
                if box:
                    current = box[2]
                    marks[current] = box[1] != " "
                    prerequisites[current] = []
                    continue
                found = re.search(r"prerequisites\s*=\s*(\[.*?\])", line)
                if found and current:
                    prerequisites[current] = json.loads(found[1])
            return marks, prerequisites

        parsed = {name: task_marks(text) for name, (_, text) in documents.items()}

        def complete(owner_feature, members):
            def done(feature_name, task):
                marks, _ = parsed.get(feature_name, ({}, {}))
                return marks.get(task, False)

            for ref in members:
                if ":" in ref and "#" in ref:
                    ref_issue, ref_task = ref.rsplit(":", 1)
                    owner = next(
                        (
                            name
                            for name, (issue, _) in documents.items()
                            if issue == ref_issue.lower()
                        ),
                        None,
                    )
                    if owner is None or not done(owner, ref_task):
                        return False
                elif not done(owner_feature, ref):
                    return False
            return True

        marks, prerequisites = parsed.get(feature, ({}, {}))
        text = documents.get(feature, (None, ""))[1]
        for line in text.splitlines():
            heading = re.match(r"### Unit \S+: (.+)", line)
            if not heading:
                continue
            members = [part.strip() for part in heading[1].split(",")]
            if any(marks.get(task, True) for task in members):
                continue
            needed = [
                ref
                for task in members
                for ref in prerequisites.get(task, [])
                if ref not in members and not (":" not in ref and ref in members)
            ]
            if complete(feature, needed):
                return members
        return []

    def investigations_in_order(self, later, earlier):
        started = []
        for identity in (later, earlier):
            result, investigation = self.flow(
                "start", "--workflow", "systemic-investigation", identity
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            started.append(investigation["run_id"])
        self._investigation_ids = {later: max(started), earlier: min(started)}

    def commission_for_feature(self, feature, workflow="owner-sdd", tasks=None):
        issue = self.issue_for_feature(feature)
        if tasks is None:
            tasks = tuple(self.ready_tasks(feature))
        return self.commission(issue, workflow=workflow, feature=feature, tasks=tasks)

    def land(self, run, feature, task, verdict):
        path = self.workspace / feature / "tasks.md"
        path.write_text(path.read_text().replace(f"- [ ] {task}", f"- [x] {task}"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text(f"Land {task} in {feature}\n")
        (run / "commit-paths.txt").write_text("")
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("advance", run.name, state["occurrence_id"], verdict)
        self.assertEqual(result.returncode, 0, (result.stderr, state))

    def owners(self):
        shown = self.git("--git-dir", str(self.hosted), "show", "-s", "--format=%b", "refs/heads/unit-owners")
        return [row for row in json.loads(shown) if not row["identity"].startswith("investigation of ")]

    def plan_unscoped_feature(self, feature, rows):
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(task_document(202, rows))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", f"Plan {feature}")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        return path

    def refused_bind(self, run):
        refused, _ = self.flow("bind", run.name)
        self.assertEqual(refused.returncode, 1, refused.stdout)
        self.assertFalse((run / "binding.json").exists())
        return refused.stderr

    def issue_run(self, feature, issue, tasks):
        self.commission(issue, feature=feature, tasks=tasks)
        inputs = dict(zip(ROUTE_INPUTS, TO_EXECUTE))
        started = self.workflow_run(REPOSITORY, {"work_unit": issue, **inputs})
        self.assertEqual(started.returncode, 1, started.stdout)
        run = self.workspace / ".specify/workflows/runs" / json.loads(started.stdout)["run_id"]
        bound, unit = self.flow("bind", run.name, "--feature", feature)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        return run, bound, unit

    def reach_execute_after(self, run, verdicts):
        for verdict in verdicts:
            result, state = self.flow("next", run.name)
            self.assertEqual(result.returncode, 0, result.stderr)
            result, state = self.flow(
                "advance", run.name, state["occurrence_id"], verdict
            )
            self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
