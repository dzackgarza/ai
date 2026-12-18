import json
import os
import shlex
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/git-stage.py"
TO_EXECUTE = (
    "analyze",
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
        lines.extend([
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
        ])
    return "\n".join([*lines, "<!-- itree-task-document:v1:end -->", ""])


TASKS = task_document(1, [
    ("T001", " ", "first/**", [], "Write first/a.txt", "Read the first file"),
    ("T002", " ", "second.txt", ["T001"], "Write second.txt", "Read both files"),
])
SUFFIXED_TASKS = task_document(2, [
    ("T000b", " ", "first/**", [], "Prepare first/a.txt", "Read the first file"),
    ("T000", " ", "second.txt", ["T000b"], "Write second.txt", "Read both files"),
])


class TaskBoundCommitTest(unittest.TestCase):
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
        self.env = {
            **os.environ,
            "GIT_SSH_COMMAND": str(transport),
            "SPECIFY_INIT_DIR": str(self.workspace),
            "UV_OFFLINE": "1",
            "PATH": f"{REPOSITORY / 'scripts'}:{os.environ['PATH']}",
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        self.env.pop("SPECKIT_TRIVIAL", None)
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
        (preparation / "tasks.md").write_text(task_document(3, [
            ("T001", " ", "source.c\nFocused preparation: just _prepare-focused", [],
             "Use just test-focused", "Pass within its original 60-second bound"),
            ("T002", " ", "other.c\nFocused preparation: just _prepare-other", [],
             "Prepare the other target", "Read other-prepared"),
        ]))
        (self.workspace / "justfile").write_text(
            'set shell := ["bash", "-euo", "pipefail", "-c"]\n'
            "_prepare-focused:\n    make built\n"
            "_prepare-other:\n    touch other-prepared\n"
            "test-focused:\n    timeout 60s ./built | tee -a assertions\n"
        )
        (self.workspace / "Makefile").write_text("built: source.c\n\tcc source.c -o built\n")
        (self.workspace / "source.c").write_text(
            '#include <stdio.h>\nint main(void) { puts("focused assertion ran"); }\n'
        )
        returned = self.workspace / "specs/004-returned"
        returned.mkdir()
        (returned / "tasks.md").write_text(SUFFIXED_TASKS.replace("issues/2", "issues/4").replace("[#2]", "[#4]").replace("- [ ]", "- [x]"))
        service = self.workspace / "specs/009-service"
        service.mkdir()
        (service / "tasks.md").write_text(task_document(8, [
            ("T001", "x", "service/**", [], "Run the service", "A command succeeds"),
            ("T003", " ", "hosts/**", ["T001", "dzackgarza/fixture#12:T003"],
             "Retire old hosts", "Existing callers record commands"),
            ("T004", " ", "controls/**", ["T001"], "Expose controls", "A client connects"),
        ]))
        recorder = self.workspace / "specs/010-recording"
        recorder.mkdir()
        (recorder / "tasks.md").write_text(task_document(12, [
            ("T003", " ", "recording/**", ["dzackgarza/fixture#8:T001"],
             "Record live operations", "A receipt survives restart"),
        ]))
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
        result = subprocess.run(
            ["speckit-flow", *args],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=120,
        )
        return result, json.loads(result.stdout) if result.stdout.strip().startswith(
            "{"
        ) else None

    def to_execute(self, identity, route_results):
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

    def tick(self, task):
        path = self.workspace / "specs/001-fixture/tasks.md"
        path.write_text(path.read_text().replace(f"- [ ] {task}", f"- [x] {task}"))
        self.git("add", "specs/001-fixture/tasks.md")

    def native_run(self, feature, **overrides):
        inputs = {
            "work_unit": feature,
            "intake_result": "analyze",
            "product_ideation_result": "framed",
            "interaction_design_result": "proposed",
            "product_design_review_result": "accepted",
            "revise_spec_result": "retained",
            "specification_review_result": "aligned",
            "analyze_result": "consistent",
            **overrides,
        }
        started = subprocess.run(
            ["specify", "workflow", "run", str(REPOSITORY / "spec-kit/workflows/owner-sdd.yml"),
             "--json", *[arg for k, v in inputs.items() for arg in ("--input", f"{k}={v}")]],
            cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stderr + started.stdout)
        return self.workspace / ".specify/workflows/runs" / json.loads(started.stdout)["run_id"]

    def test_focused_preparation_returns_to_the_bound_unit_before_commit(self):
        run = self.native_run("specs/003-preparation")
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, binding = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])
        planned = self.git("rev-parse", "HEAD")
        bound = (run / "binding.json").read_bytes()
        source = self.workspace / "source.c"
        original = source.read_text()
        built = self.workspace / "built"
        assertions = self.workspace / "assertions"

        def focused():
            return subprocess.run(
                ["just", "test-focused"], cwd=self.workspace, env=self.env,
                capture_output=True, text=True, timeout=65,
            )

        def prepare():
            nonlocal state
            result, state = self.flow(
                "advance", run_id, state["occurrence_id"], "prepare_focused"
            )
            return result

        def check_uncommitted():
            self.assertEqual((run / "binding.json").read_bytes(), bound)
            self.assertEqual(self.git("rev-parse", "HEAD"), planned)
            self.assertEqual(self.git("--git-dir", str(self.hosted), "rev-parse", "main"), planned)
            self.assertFalse((self.workspace / "other-prepared").exists())

        self.assertFalse(built.exists())
        result = prepare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        check_uncommitted()
        self.assertTrue(built.is_file())
        self.assertFalse(assertions.exists())
        first = focused()
        self.assertEqual(first.returncode, 0, first.stderr)
        self.assertEqual(first.stdout.strip(), "focused assertion ran")

        before = built.stat().st_mtime_ns
        result = prepare()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(built.stat().st_mtime_ns, before)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        check_uncommitted()

        source.write_text("this does not compile\n")
        result = prepare()
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertEqual(state["current_step_id"], "prepare-focused")
        check_uncommitted()
        self.assertEqual(assertions.read_text(), "focused assertion ran\n")

        source.write_text(original.replace("focused assertion ran", "updated focused assertion ran"))
        result, state = self.flow("resume", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        check_uncommitted()
        self.assertEqual(assertions.read_text(), "focused assertion ran\n")
        last = focused()
        self.assertEqual(last.returncode, 0, last.stderr)
        self.assertEqual(last.stdout.strip(), "updated focused assertion ran")
        attempts = [
            json.loads(line)
            for line in (run / "focused-preparation.jsonl").read_text().splitlines()
        ]
        self.assertEqual(len(attempts), 4)
        self.assertEqual([entry["exit_code"] == 0 for entry in attempts], [True, True, False, True])
        for entry in attempts:
            self.assertEqual(entry["command"], ["just", "_prepare-focused"])
            self.assertGreaterEqual(entry["elapsed_seconds"], 0)
        self.assertIn("up to date", attempts[1]["stdout"] + attempts[1]["stderr"])
        self.assertIn("error:", attempts[2]["stderr"])

    def test_bind_respects_cross_feature_prerequisites(self):
        result, state = self.flow("start", "specs/009-service")
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        result, _ = self.flow("advance", run, state["occurrence_id"], "analyze")
        self.assertEqual(result.returncode, 0, result.stderr)
        result, binding = self.flow("bind", run)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T004"])
        self.assertEqual(binding["paths"], ["controls/**"])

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

    def test_assignment_finds_work_outside_the_waiting_feature(self):
        repository = "dzackgarza/chat-on-steroids"
        feature = "specs/003-preparation"
        plan = self.workspace / feature / "tasks.md"
        plan.write_text(plan.read_text().replace(
            "[#3](https://github.com/dzackgarza/fixture/issues/3)",
            "[#12](https://github.com/dzackgarza/chat-on-steroids/issues/12)",
        ))
        self.git("add", str(plan))

        service = self.workspace / "specs/009-service/tasks.md"
        service.write_text(service.read_text().replace("- [ ] T004", "- [x] T004"))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(service))
        self.git("commit", "-qm", "Fixture starts with the control unit complete")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")

        def native(run, *inputs):
            argv = ["specify", "workflow", "resume" if inputs else "status", run.name, "--json", *inputs]
            result = subprocess.run(argv, cwd=self.workspace, env=self.env,
                                    capture_output=True, text=True, timeout=30)
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            return json.loads(result.stdout)

        def occurrence(state):
            gate = state["gate"]
            return "/".join([*(str(part) for part in gate.get("scope_path", [])), gate["step_id"]])

        blocked = self.native_run(feature)
        result, bound = self.flow("bind", blocked.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bound["tasks"], ["T001"])
        state = native(blocked)
        result, _ = self.flow("block", blocked.name, occurrence(state), "Compiler fixture unavailable")
        self.assertEqual(result.returncode, 0, result.stderr)
        original = (blocked / "binding.json").read_bytes()
        source = self.workspace / "source.c"
        source.write_text(source.read_text() + "\n")
        self.git("add", str(source))
        original_source = self.git("show", ":source.c")
        result, assignment = self.flow("assign", repository)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((assignment.get("feature"), assignment.get("tasks")), (feature, ["T002"]), assignment)
        self.assertEqual((blocked / "binding.json").read_bytes(), original)
        result, started = self.flow(*shlex.split(assignment["command"])[1:])
        self.assertEqual(result.returncode, 0, result.stderr)
        sibling = self.workspace / ".specify/workflows/runs" / started["run_id"]
        state = native(sibling, *[arg for k, v in {
                 "intake_result": "analyze", "product_ideation_result": "framed",
                 "interaction_design_result": "proposed", "product_design_review_result": "accepted",
                 "revise_spec_result": "retained", "specification_review_result": "aligned",
                 "analyze_result": "consistent",
             }.items() for arg in ("--input", f"{k}={v}")])
        result, unit = self.flow("bind", sibling.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T002"])
        other = self.workspace / "other.c"
        other.write_text("int receipt(void) { return 42; }\n")
        plan = self.workspace / feature / "tasks.md"
        plan.write_text(plan.read_text().replace("- [ ] T002", "- [x] T002"))
        self.git("add", str(other), str(plan))
        (sibling / "commit-message.txt").write_text("Publish independent receipt target\n")
        (sibling / "commit-paths.txt").write_text("other.c\n")
        result, state = self.flow("advance", sibling.name, occurrence(state), "executed")
        self.assertEqual(result.returncode, 0, result.stderr)
        sha = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/main").split()[0], sha)
        self.assertIn("Spec-Kit-Tasks: T002", self.git("show", "-s", "--format=%B", sha))
        self.assertEqual((blocked / "binding.json").read_bytes(), original)
        self.assertEqual(self.git("show", ":source.c"), original_source)
        self.assertTrue(source.read_text().endswith("\n\n"))
        self.assertEqual(self.git("--git-dir", str(self.hosted), "show", f"{sha}:other.c"), other.read_text().strip())
        _, finishing = self.flow("assign", repository)
        self.assertEqual((finishing["run_id"], finishing["tasks"]), (sibling.name, ["T002"]))
        completed = native(sibling, "--input", "converge_result=converged", "--input",
                           "audit_contribution_result=aligned", "--input", "deliver_result=delivered")
        self.assertEqual(completed["status"], "completed", completed)
        _, exhausted = self.flow("assign", repository)
        self.assertIsNone(exhausted["command"], exhausted)
        state = native(blocked)
        result, _ = self.flow("unblock", blocked.name, occurrence(state), "Compiler fixture restored")
        self.assertEqual(result.returncode, 0, result.stderr)
        _, resumed = self.flow("assign", repository)
        self.assertEqual((resumed["run_id"], resumed["tasks"]), (blocked.name, ["T001"]))

    def test_only_a_landed_provider_releases_cutover(self):
        service = "specs/009-service"
        recorder = "specs/010-recording"
        run = self.native_run(service)
        self.assertIn("010-recording/tasks.md:T003", (run / "dependencies.dot").read_text())
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T004"], result.stderr)
        self.land(run, service, "T004", "task_done")
        other = self.native_run(recorder)
        result, unit = self.flow("bind", other.name)
        self.assertEqual(unit["tasks"], ["T003"], result.stderr)
        path = self.workspace / recorder / "tasks.md"
        path.write_text(path.read_text().replace("- [ ] T003", "- [x] T003"))
        self.git("add", str(path))
        refused, _ = self.flow("bind", run.name)
        self.assertEqual(refused.returncode, 1)
        self.assertIn("010-recording/tasks.md:T003", refused.stderr)
        self.assertFalse((run / "binding.json").exists())
        self.land(other, recorder, "T003", "executed")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T003"], result.stderr)

    def test_invalid_prerequisite_stops_task_publication(self):
        run = self.native_run("specs/009-service", intake_result="tasks", plan_result="retained",
                              speckit_review_plan_verdict="approve", checklist_result="checked")
        path = self.workspace / "specs/009-service/tasks.md"
        path.write_text(path.read_text().replace("fixture#12:T003", "fixture#99:T003"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Plan cutover\n")
        before = self.git("rev-parse", "HEAD")
        result, state = self.flow("next", run.name)
        self.assertEqual(state["gate"]["step_id"].split(":")[-1], "tasks", state)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "tasked")
        self.assertEqual(result.returncode, 1, state)
        error = json.loads((run / "state.json").read_text())["step_results"]["git-commit-tasks"]["output"]["stderr"]
        self.assertIn("fixture#99:T003", error)
        self.assertEqual(self.git("rev-parse", "HEAD"), before)

    def test_commit_rechecks_the_provider(self):
        run = self.native_run("specs/010-recording")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T003"], result.stderr)
        provider = self.workspace / "specs/009-service/tasks.md"
        provider.write_text(provider.read_text().replace("- [x] T001", "- [ ] T001"))
        self.git("add", str(provider))
        subprocess.run(["git", "commit", "-qm", "Reopen service foundation"], check=True,
                       cwd=self.workspace, env={**self.env, "SPECKIT_TRIVIAL": "1"})
        before = self.git("rev-parse", "HEAD")
        path = self.workspace / "specs/010-recording/tasks.md"
        path.write_text(path.read_text().replace("- [ ] T003", "- [x] T003"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Land recording\n")
        (run / "commit-paths.txt").write_text("")
        _, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 1, state)
        self.assertIn("009-service/tasks.md:T001", self.step_error(run))
        self.assertEqual(json.loads((run / "binding.json").read_text()), unit)
        self.assertEqual(self.git("rev-parse", "HEAD"), before)

    def test_cycles_and_membership_at_analysis(self):
        feature = "specs/001-fixture"
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run(feature)
        path = self.workspace / feature / "tasks.md"
        grouped = task_document(1, [
            ("T001", " ", "first/**", [], "Write file", "Read file"),
            ("T002", " ", "first/**", ["T003"], "Consume data", "Read data"),
            ("T003", " ", "second.txt", ["T001"], "Produce data", "Data available"),
        ]).replace("Unit 1: T001", "Unit 1: T001, T002").replace("### Unit 2: T002\nPaths: first/**\n", "")
        def validate(candidate):
            path.write_text(candidate)
            return subprocess.run(
                ["python3", str(HELPER), "validate-tasks"], cwd=self.workspace,
                env={**self.env, "SPECKIT_GIT_RUN": run.name}, capture_output=True, text=True,
            )

        control = validate(TASKS)
        self.assertEqual(control.returncode, 0, control.stderr)
        self.assertEqual(json.loads(control.stdout)["ready"][0]["tasks"], ["T001"])
        cases = [
            (TASKS.replace("prerequisites = []", 'prerequisites = ["T002"]'), ["T001", "T002"]),
            (grouped, ["T001", "T002", "T003"]),
            (grouped.replace('["T003"]', '[]').replace("prerequisites = []", 'prerequisites = ["T002"]', 1),
             ["T001", "T002"]),
            (TASKS.replace("- [ ] T002", "- [x] T002"), ["T001", "T002"]),
            (TASKS.replace("Unit 2: T002", "Unit 2: T003"), ["T002", "T003"]),
            (TASKS.replace('["T001"]', '["T001", "T001"]'), ["T001", "T002"]),
            (TASKS.replace('["T001"]', '["T099"]'), ["T002", "T099"]),
            (TASKS.replace("    prerequisites = []\n", ""), []),
            ("### Unit 1: T001\nPaths: src\n- [ ] T001 Old list\n", []),
        ]
        for candidate, affected in cases:
            with self.subTest(candidate=candidate):
                check = validate(candidate)
                self.assertEqual(check.returncode, 1, check.stdout)
                self.assertIn(f"{feature}/tasks.md", check.stderr)
                for task in affected:
                    self.assertIn(task, check.stderr)

    def test_grouped_returned_work(self):
        feature = "specs/004-returned"
        run = self.native_run(feature)
        path = self.workspace / feature / "tasks.md"
        addition = task_document(2, [
            ("T001", " ", "first/**", ["T000"], "Write file", "Read file"),
            ("T002", " ", "first/**", ["T001"], "Use file", "Verify content"),
        ]).split("### Unit 1: T001", 1)[1].replace("### Unit 2: T002\nPaths: first/**\n", "")
        path.write_text(path.read_text().split("<!-- itree-task-document:v1:end")[0]
                        + "### Unit 3: T001, T002" + addition.replace("order = 0", "order = 2").replace("order = 1", "order = 3"))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T001", "T002"], result.stderr)
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.land(run, feature, "T002", "executed")
        self.assertIn("Spec-Kit-Tasks: T001, T002", self.git("show", "-s", "--format=%B", "HEAD"))

    def test_bind_after_consumed_decomposition(self):
        runs = self.workspace / ".specify/workflows/runs"
        fixture = Path(__file__).parent / "fixtures/consumed-decomposition"
        shutil.copytree(fixture, runs)
        run_id = "52c5917d"
        state = runs / run_id / "state.json"
        binding = runs / run_id / "binding.json"
        consumed = state.read_text()
        waiting = json.loads(consumed)
        waiting["inputs"]["decompositions"] = ""
        waiting["current_step_id"] = "await-decomposition"
        state.write_text(json.dumps(waiting))
        refused, _ = self.flow("bind", run_id)
        self.assertEqual(refused.returncode, 1, refused.stderr)
        self.assertEqual(binding.read_bytes(), (fixture / run_id / "binding.json").read_bytes())

        state.write_text(consumed)
        result, replacement = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(replacement, {
            "unit": "1", "tasks": ["T001"], "paths": ["first/**"],
            "feature": "specs/001-fixture", "base_sha": self.git("rev-parse", "HEAD"),
        })
        repeated, _ = self.flow("bind", run_id)
        self.assertEqual(repeated.returncode, 1, repeated.stderr)
        self.assertEqual(json.loads(binding.read_text()), replacement)

    def test_explicit_checkpoint_inputs_and_native_failure_output(self):
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        planned = self.git("rev-parse", "HEAD")
        (self.workspace / "other.txt").write_text("another staged file\n")
        self.git("add", "other.txt")
        (self.workspace / "first").mkdir()
        candidate = self.workspace / "first/a.txt"
        candidate.write_text("broken\n")
        hook = self.workspace / ".git/hooks/pre-commit"
        hook.write_text(
            f"#!/bin/sh\npython3 '{HELPER}' guard-commit || exit $?\n"
            "if git show :first/a.txt | grep -qx fixed; then exit 0; fi\n"
            "printf 'first/a.txt:1: error: rejected\\n' >&2\n"
            "printf '    explanatory continuation\\nRead systematic-debugging\\n' >&2\n"
            "exit 17\n"
        )
        self.env["SPECKIT_EDITABLE_ROOTS"] = '["first"]'
        result, _ = self.flow("advance", run_id, state["occurrence_id"], "task_done",
                              "--path", "other.txt", "--message", "Invalid path")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")
        self.assertEqual(json.loads((run / "state.json").read_text())["status"], "paused")
        result, failed = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done",
            "--path", "first/a.txt", "--message", "T001 Write first/a.txt"
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIsNotNone(failed, result.stderr)
        self.assertEqual(failed["current_step_id"], "git-commit-execute")
        native = json.loads((run / "state.json").read_text())["step_results"]["git-commit-execute"]["output"]
        self.assertEqual(failed["failure_output"], native)
        self.assertIn("explanatory continuation", native["stderr"])
        self.assertIn("Read systematic-debugging", native["stderr"])
        _, again = self.flow("next", run_id)
        self.assertEqual(again["failure_output"], native)
        self.assertEqual(again["bound_unit"]["tasks"], ["T001"])
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual(self.git("--git-dir", str(self.hosted), "rev-parse", "main"), planned)
        result, retry = self.flow("resume", run_id, "--path", "first/a.txt", "--message", "T001 Write first/a.txt")
        self.assertEqual(result.returncode, 1)
        self.assertEqual(retry["failure_output"], json.loads((run / "state.json").read_text())["step_results"]["git-commit-execute"]["output"])
        candidate.write_text("fixed\n")
        result, landed = self.flow("resume", run_id, "--path", "first/a.txt", "--message", "T001 Write first/a.txt")
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        revision = self.git("rev-parse", "HEAD")
        self.assertNotEqual(revision, planned)
        self.assertEqual(self.git("--git-dir", str(self.hosted), "rev-parse", "main"), revision)
        self.assertEqual(sorted(self.git("show", "--format=", "--name-only", revision).splitlines()),
                         ["first/a.txt", "specs/001-fixture/tasks.md"])
        self.assertIn("Spec-Kit-Tasks: T001", self.git("show", "-s", "--format=%B", revision))
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")
        self.assertFalse((run / "binding.json").exists())

    def test_two_units_land_as_two_bound_commits(self):
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        planned = self.git("rev-parse", "HEAD")

        (self.workspace / "other.txt").write_text("staged by another agent\n")
        self.git("add", "other.txt")
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("first\n")
        (self.workspace / "second.txt").write_text("second\n")
        (self.workspace / "notes.txt").write_text("undeclared\n")
        self.git("add", "first/a.txt", "second.txt", "notes.txt")
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text("first/a.txt\nsecond.txt\nnotes.txt\n")

        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done"
        )
        self.assertEqual(
            (result.returncode, state["current_step_id"]),
            (1, "git-commit-execute"),
            state,
        )
        self.assertIn("No unit is bound", self.step_error(run))
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)

        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        binding = json.loads((run / "binding.json").read_text())
        self.assertEqual(
            {key: binding[key] for key in ("unit", "tasks", "paths", "base_sha")},
            {
                "unit": "1",
                "tasks": ["T001"],
                "paths": ["first/**"],
                "base_sha": planned,
            },
        )
        result, _ = self.flow("bind", run_id)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("binding is open", result.stderr)
        self.tick("T001")

        result, state = self.flow("resume", run_id)
        self.assertEqual(result.returncode, 1, state)
        self.assertIn(
            "second.txt belongs to unit 2, which has not landed", self.step_error(run)
        )
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)

        self.git("rm", "-q", "--cached", "second.txt")
        (run / "commit-paths.txt").write_text("first/a.txt\nnotes.txt\n")
        result, state = self.flow("resume", run_id)
        self.assertEqual(result.returncode, 0, (run / "state.json").read_text())
        first = self.git("rev-parse", "HEAD")
        self.assertEqual(
            sorted(self.git("show", "--format=", "--name-only", first).splitlines()),
            ["first/a.txt", "notes.txt", "specs/001-fixture/tasks.md"],
        )
        trailers = self.git("show", "-s", "--format=%(trailers:only)", first)
        self.assertIn("Spec-Kit-Tasks: T001", trailers)
        self.assertIn("Spec-Kit-Undeclared: notes.txt", trailers)
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")
        self.assertFalse((run / "binding.json").exists())
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), first
        )
        self.assertEqual(json.loads((run / "units.jsonl").read_text())["sha"], first)

        upstream = Path(self.workspace.parent / "upstream")
        subprocess.run(
            [
                "git",
                "clone",
                "-q",
                "git@github.com:dzackgarza/fixture.git",
                str(upstream),
            ],
            env=self.env,
            check=True,
        )
        (upstream / "remote.txt").write_text("another checkout\n")
        subprocess.run(
            ["git", "add", "remote.txt"], cwd=upstream, env=self.env, check=True
        )
        subprocess.run(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "commit",
                "-q",
                "-m",
                "Move the remote",
            ],
            cwd=upstream,
            env=self.env,
            check=True,
        )
        subprocess.run(
            ["git", "-c", "core.hooksPath=/dev/null", "push", "-q", "origin", "main"],
            cwd=upstream,
            env=self.env,
            check=True,
        )

        result, _ = self.flow("bind", run_id)
        self.assertEqual(
            json.loads((run / "binding.json").read_text())["tasks"], ["T002"]
        )
        self.git("add", "second.txt")
        self.tick("T002")
        (run / "commit-message.txt").write_text("T002 Write second.txt\n")
        (run / "commit-paths.txt").write_text("second.txt\n")
        result, state = self.flow("advance", run_id, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)

        ledger = [
            json.loads(line) for line in (run / "units.jsonl").read_text().splitlines()
        ]
        self.assertEqual([row["tasks"] for row in ledger], [["T001"], ["T002"]])
        second = ledger[1]["sha"]
        self.assertEqual(self.git("rev-parse", f"{second}^"), first)
        self.assertEqual(
            (self.workspace / "remote.txt").read_text(), "another checkout\n"
        )
        self.assertEqual(
            sorted(self.git("show", "--format=", "--name-only", second).splitlines()),
            ["second.txt", "specs/001-fixture/tasks.md"],
        )
        self.assertIn(
            "Spec-Kit-Tasks: T002",
            self.git("show", "-s", "--format=%(trailers:only)", second),
        )
        self.git("fetch", "-q", "origin", "main")
        self.git("merge-base", "--is-ancestor", second, "FETCH_HEAD")
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")

    def test_suffixed_planner_task_binds_in_declared_order(self):
        result, state = self.flow("start", "specs/002-suffixed")
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        result, state = self.flow("advance", run_id, state["occurrence_id"], "analyze")
        self.assertEqual(result.returncode, 0, result.stderr)
        run = self.workspace / ".specify/workflows/runs" / run_id
        planned = self.git("rev-parse", "HEAD")

        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        binding = json.loads((run / "binding.json").read_text())
        self.assertEqual(
            {key: binding[key] for key in ("unit", "tasks", "paths", "base_sha")},
            {
                "unit": "1",
                "tasks": ["T000b"],
                "paths": ["first/**"],
                "base_sha": planned,
            },
        )

    def test_route_without_task_list_has_no_binding(self):
        state = self.to_execute("fixture source route", ("source",))
        result, _ = self.flow("bind", state["run_id"])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("source route", result.stderr)

    def test_red_regression_commits_without_binding(self):
        result, state = self.flow("start", "fixture red regression")
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "bug"
        )
        self.assertIn("reproduce", state["gate"]["step_id"].split(":"), state)
        (self.workspace / "regression.txt").write_text("red\n")
        self.git("add", "regression.txt")
        (run / "commit-message.txt").write_text("Reproduce the fixture defect\n")
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "red_verified"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            self.git("show", "-s", "--format=%s", "HEAD"),
            "Reproduce the fixture defect",
        )
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            self.git("rev-parse", "HEAD"),
        )

    def test_isolated_branch_checkpoint_preserves_local_main(self):
        self.git("switch", "-qc", "isolated")
        main_checkout = self.workspace.parent / "main-checkout"
        self.git("worktree", "add", "-q", str(main_checkout), "main")
        (main_checkout / "other-main.txt").write_text("unpublished main work\n")
        subprocess.run(
            ["git", "-c", "core.hooksPath=/dev/null", "add", "other-main.txt"],
            cwd=main_checkout,
            env=self.env,
            check=True,
        )
        subprocess.run(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "commit",
                "-q",
                "-m",
                "Move only local main",
            ],
            cwd=main_checkout,
            env=self.env,
            check=True,
        )
        local_main = self.git("rev-parse", "main")
        (main_checkout / "dirty.txt").write_text("preserve this dirty file\n")
        upstream = self.workspace.parent / "isolated-upstream"
        subprocess.run(
            [
                "git",
                "clone",
                "-q",
                "git@github.com:dzackgarza/fixture.git",
                str(upstream),
            ],
            env=self.env,
            check=True,
        )
        (upstream / "upstream.txt").write_text("published independently\n")
        subprocess.run(
            ["git", "add", "upstream.txt"], cwd=upstream, env=self.env, check=True
        )
        subprocess.run(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "commit",
                "-q",
                "-m",
                "Advance remote main",
            ],
            cwd=upstream,
            env=self.env,
            check=True,
        )
        subprocess.run(
            ["git", "-c", "core.hooksPath=/dev/null", "push", "-q", "origin", "main"],
            cwd=upstream,
            env=self.env,
            check=True,
        )
        result, state = self.flow("start", "fixture isolated red regression")
        self.assertEqual(result.returncode, 0, result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "bug"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        (self.workspace / "regression.txt").write_text("red\n")
        self.git("add", "regression.txt")
        (run / "commit-message.txt").write_text(
            "Reproduce the isolated fixture defect\n"
        )
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "red_verified"
        )
        self.assertEqual(result.returncode, 0, (run / "state.json").read_text())
        self.assertEqual(self.git("symbolic-ref", "--short", "HEAD"), "isolated")
        self.assertEqual(
            self.git("show", "-s", "--format=%s", "HEAD^1"),
            "Reproduce the isolated fixture defect",
        )
        self.assertEqual(self.git("rev-parse", "main"), local_main)
        self.assertEqual(
            (main_checkout / "dirty.txt").read_text(), "preserve this dirty file\n"
        )
        self.assertEqual(
            (self.workspace / "upstream.txt").read_text(), "published independently\n"
        )
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            self.git("rev-parse", "HEAD"),
        )

    def test_workflow_design_checkpoints_preserve_foreign_index(self):
        feature = "specs/005-design-checkpoints"
        documents = self.workspace / feature
        documents.mkdir(parents=True)
        research = documents / "research.md"
        plan = documents / "plan.md"
        objective = documents / "spec.md"
        research.write_text("")
        plan.write_text("")
        objective.write_text("# Objective\n\nPreserve native evidence and foreign index entries.\n")
        constitution = self.workspace / ".specify/memory/constitution.md"
        constitution.parent.mkdir(parents=True)
        constitution.write_text("# Fixture constitution\n\n## Core Principles\nPreserve native ownership.\n")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", feature)
        self.git("commit", "-qm", "Prepare the workflow-design fixture")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")

        foreign = self.workspace / "foreign.txt"
        foreign.write_text("foreign staged bytes\n")
        self.git("add", "foreign.txt")
        foreign.write_text("foreign worktree bytes\n")

        def git_bytes(*args):
            return subprocess.check_output(
                ["git", *args], cwd=self.workspace, env=self.env
            )

        foreign_blob = git_bytes("show", ":foreign.txt")
        foreign_entry = self.git("ls-files", "--stage", "--", "foreign.txt")
        base = self.git("rev-parse", "HEAD")
        result, state = self.flow(
            "start", "--workflow", "workflow-design",
            f"design:{feature}:evidence-checkpoints",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        frozen = (run / "workflow.yml").read_bytes()
        (run / "request.md").write_text("Record and plan the F12 evidence checkpoint correction.\n")

        def work_context(current, outcome, body):
            (run / "work.md").write_text(
                f"Occurrence: {current['occurrence_id']}\nOutcome: {outcome}\n{body}\n"
            )

        work_context(state, "framed", "Frame the F12 native evidence correction.")
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "framed"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("observe", state["gate"]["step_id"].split(":"), state)

        research_name = f"{feature}/research.md"
        plan_name = f"{feature}/plan.md"
        refusals = [
            ("wrong document", ["--path", f"{feature}/spec.md", "--message", "Wrong document"]),
            ("multiple", [
                "--path", research_name, "--path", plan_name,
                "--message", "Multiple documents",
            ]),
        ]
        for name, arguments in refusals:
            with self.subTest(refusal=name):
                native_state = (run / "state.json").read_bytes()
                result, _ = self.flow(
                    "advance", state["run_id"], state["occurrence_id"], "recorded", *arguments
                )
                self.assertNotEqual(result.returncode, 0)
                self.assertEqual(self.git("rev-parse", "HEAD"), base)
                self.assertEqual((run / "state.json").read_bytes(), native_state)
                self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)

        work_context(state, "recorded", "Check the native observations guard.")
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "recorded",
            "--path", research_name, "--message", "Record F12 observations",
        )
        self.assertIsNotNone(state, result.stderr)
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertIn("observations", state["current_step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), base)
        self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)

        research.write_text(
            "# Observations\n\nFinding F12: the explicit checkpoint preserves foreign index entries.\n"
        )
        native_state = (run / "state.json").read_bytes()
        rejection = subprocess.run(
            [
                "python3", str(HELPER), "stage-document", state["run_id"],
                "Record F12 observations", research_name,
            ],
            cwd=self.workspace,
            env={**self.env, "SPECKIT_EDITABLE_ROOTS": '["foreign-root"]'},
            capture_output=True,
            text=True,
            timeout=15,
        )
        self.assertNotEqual(rejection.returncode, 0)
        self.assertEqual(self.git("rev-parse", "HEAD"), base)
        self.assertEqual((run / "state.json").read_bytes(), native_state)
        self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)
        result, state = self.flow(
            "resume", state["run_id"],
            "--path", research_name, "--message", "Record F12 observations",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("diagnose", state["gate"]["step_id"].split(":"), state)
        observed = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("show", "-s", "--format=%P", observed), base)
        self.assertEqual(self.git("diff", "--name-only", "--no-renames", base, observed), research_name)
        self.assertEqual(git_bytes("show", f"{observed}:{research_name}"), research.read_bytes())
        observation_message = self.git("show", "-s", "--format=%B", observed)
        self.assertIn(f"Spec-Kit-Run: {state['run_id']}", observation_message)
        self.assertIn("Spec-Kit-Step: git-commit-observe", observation_message)
        self.assertNotIn("Spec-Kit-Tasks:", observation_message)
        self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)

        work_context(
            state, "compared",
            "Finding: F12\nCompare the native evidence guard with the explicit checkpoint.",
        )
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "compared"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("plan", state["gate"]["step_id"].split(":"), state)
        work_context(
            state, "change",
            "Finding: F12\nWorkflow: owner-sdd\nDecision: git-commit-execute\n"
            "Commit one current design document without consuming foreign staged files.",
        )
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "change",
            "--path", plan_name, "--message", "Plan the F12 evidence checkpoint",
        )
        self.assertIsNotNone(state, result.stderr)
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertIn("proposal", state["current_step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), observed)
        self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)

        plan.write_text(
            "# Plan\n\nFinding F12: commit only the current document through a temporary index.\n"
        )
        result, state = self.flow(
            "resume", state["run_id"],
            "--path", plan_name, "--message", "Plan the F12 evidence checkpoint",
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertIn("implement", state["gate"]["step_id"].split(":"), state)
        planned = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("show", "-s", "--format=%P", planned), observed)
        self.assertEqual(self.git("diff", "--name-only", "--no-renames", observed, planned), plan_name)
        self.assertEqual(git_bytes("show", f"{planned}:{plan_name}"), plan.read_bytes())
        self.assertEqual(self.git("rev-list", "--count", f"{base}..{planned}"), "2")
        plan_message = self.git("show", "-s", "--format=%B", planned)
        self.assertIn(f"Spec-Kit-Run: {state['run_id']}", plan_message)
        self.assertIn("Spec-Kit-Step: git-commit-plan", plan_message)
        self.assertNotIn("Spec-Kit-Tasks:", plan_message)

        self.assertEqual((run / "workflow.yml").read_bytes(), frozen)
        self.assertEqual(self.git("--git-dir", str(self.hosted), "rev-parse", "main"), base)
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "foreign.txt")
        self.assertEqual(git_bytes("show", ":foreign.txt"), foreign_blob)
        self.assertEqual(self.git("ls-files", "--stage", "--", "foreign.txt"), foreign_entry)
        self.assertEqual(foreign.read_bytes(), b"foreign worktree bytes\n")
        for content in (research.read_text(), plan.read_text(), (run / "work.md").read_text()):
            self.assertRegex(content, r"(?<!\w)F12(?!\w)")
        self.assertFalse((run / "binding.json").exists())
        self.assertFalse((run / "commit-paths.txt").exists())
        self.assertFalse((run / "commit-message.txt").exists())


if __name__ == "__main__":
    unittest.main()
