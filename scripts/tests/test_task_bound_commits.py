import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/git-stage.py"
TASKS = """# Tasks: fixture

### Unit 1: T001
Paths: first/**

- [ ] T001 Write first/a.txt

### Unit 2: T002
Paths: second.txt

- [ ] T002 Write second.txt
"""
SUFFIXED_TASKS = """# Tasks: suffixed fixture

### Unit 1: T000b
Paths: first/**

- [ ] T000b Prepare first/a.txt

### Unit 2: T000
Paths: second.txt

- [ ] T000 Write second.txt
"""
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
        (preparation / "tasks.md").write_text(
            "### Unit 1: T001\nPaths: source.c\n"
            "Focused preparation: just _prepare-focused\n\n"
            "- [ ] T001 Use just test-focused within its original 60-second bound.\n"
            "### Unit 2: T002\nPaths: other.c\n"
            "Focused preparation: just _prepare-other\n\n"
            "- [ ] T002 Prepare the other target.\n"
        )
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

    def test_focused_preparation_returns_to_the_bound_unit_before_commit(self):
        inputs = {
            "work_unit": "specs/003-preparation",
            "intake_result": "analyze",
            "product_ideation_result": "framed",
            "interaction_design_result": "proposed",
            "product_design_review_result": "accepted",
            "revise_spec_result": "retained",
            "specification_review_result": "aligned",
            "analyze_result": "consistent",
        }
        started = subprocess.run(
            ["specify", "workflow", "run", str(REPOSITORY / "spec-kit/workflows/owner-sdd.yml"),
             "--json", *[arg for k, v in inputs.items() for arg in ("--input", f"{k}={v}")]],
            cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stderr + started.stdout)
        result, state = self.flow("next", json.loads(started.stdout)["run_id"])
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


if __name__ == "__main__":
    unittest.main()
