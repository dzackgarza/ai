import json
import os
import shutil
import subprocess
import unittest
import tempfile
from pathlib import Path

from test_task_bound_commits import task_document


class OwnerWorkflowGateTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="owner-sdd-gate-test-")
        self.addCleanup(temp.cleanup)
        workspace = Path(temp.name)
        subprocess.run(["git", "init", "-q", str(workspace)], check=True)
        spec = workspace / ".specify"
        spec.mkdir()
        (spec / "integration.json").write_text(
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
        self.workspace = workspace

    def test_convergence_reaches_audit_gate_without_codex_cli(self):
        tools = self.workspace / "native-tools"
        tools.mkdir()
        for name in ("speckit-flow", "specify", "uv", "python3", "git", "sh", "bash"):
            executable = shutil.which(name)
            self.assertIsNotNone(
                executable, f"Required native command is unavailable: {name}"
            )
            (tools / name).symlink_to(Path(executable).resolve())
        env = {
            **os.environ,
            "PATH": str(tools),
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        self.assertIsNone(shutil.which("codex", path=env["PATH"]))
        started = subprocess.run(
            ["speckit-flow", "start", "fixture native subagent contribution review"],
            cwd=self.workspace,
            env=env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        state = json.loads(started.stdout)
        for stage, result in (
            ("intake", "source"),
            ("execute", "executed"),
            ("converge", "converged"),
        ):
            self.assertEqual(state["status"], "paused", state)
            self.assertIn(stage, state["gate"]["step_id"].split(":"), state)
            advanced = subprocess.run(
                [
                    "speckit-flow",
                    "advance",
                    state["run_id"],
                    state["occurrence_id"],
                    result,
                ],
                cwd=self.workspace,
                env=env,
                capture_output=True,
                text=True,
                timeout=30,
            )
            self.assertEqual(advanced.returncode, 0, advanced.stdout + advanced.stderr)
            state = json.loads(advanced.stdout)
        self.assertEqual(state["status"], "paused", state)
        self.assertEqual(state["execution_state"], "ready", state)
        self.assertIn("audit-contribution", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(
            set(state["gate"]["options"]), {"aligned", "findings_applied", "tasks_appended", "reject"}
        )

    def test_exhausted_writing_run_requires_linked_successor(self):
        for workflow, preamble in (
            ("writing", ("draft", "skills_read")),
            ("source-transfer", ("transfer", "skills_read", "source_read")),
            ("mathematical-monograph", ("author", "skills_read")),
        ):
            with self.subTest(workflow=workflow):
                identity = f"repair a {workflow} manuscript"
                result, state = self.flow("start", "--workflow", workflow, identity)
                self.assertEqual(result.returncode, 0, result.stderr)
                predecessor = state["run_id"]
                run = self.workspace / ".specify/workflows/runs" / predecessor
                original = (run / "workflow.yml").read_bytes()
                (run / "request.md").write_text("Original acceptance: correct the manuscript.\n")
                for verdict in (*preamble, *(["written", "tasks_appended"] * 10)):
                    result, state = self.flow("advance", predecessor, state["occurrence_id"], verdict)
                self.assertEqual((result.returncode, state["status"]), (1, "failed"))
                self.assertEqual(state["current_step_id"], f"{workflow}-not-complete-failure")
                result, state = self.flow("start", "--workflow", workflow, identity)
                self.assertEqual((result.returncode, state["run_id"]), (1, predecessor))
                other = "source-transfer" if workflow == "writing" else "writing"
                result, _ = self.flow("start", "--workflow", other, "--supersede", predecessor, identity)
                self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
                result, successor = self.flow("start", "--workflow", workflow, "--supersede", predecessor, identity)
                self.assertEqual(result.returncode, 0, result.stderr)
                self.assertEqual(successor["supersedes"], predecessor)
                self.assertNotEqual(successor["run_id"], predecessor)
                result, recovered = self.flow("next", predecessor)
                self.assertEqual(recovered["run_id"], successor["run_id"])
                result, recovered = self.flow("start", "--workflow", workflow, "--supersede", predecessor, identity)
                self.assertEqual(recovered["run_id"], successor["run_id"])
                self.assertEqual((run / "request.md").read_text(), "Original acceptance: correct the manuscript.\n")
                self.assertEqual((run / "workflow.yml").read_bytes(), original)

    def flow(self, *args, env=None):
        result = subprocess.run(
            ["speckit-flow", *args], cwd=self.workspace, env=env,
            capture_output=True, text=True, timeout=30,
        )
        return result, json.loads(result.stdout) if result.stdout.strip() else None

    def git(self, *args, env=None):
        return subprocess.run(
            ["git", *args], cwd=self.workspace, env=env,
            capture_output=True, text=True, check=True,
        ).stdout.strip()

    def enrolled_feature(self):
        hosted = self.workspace.parent / (self.workspace.name + "-hosted.git")
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(hosted)], check=True)
        self.addCleanup(shutil.rmtree, hosted)
        transport = self.workspace / ".git/hosted-transport"
        transport.write_text(
            "#!/bin/sh\ncase \"$*\" in\n"
            f"*git-receive-pack*) exec git-receive-pack '{hosted}';;\n"
            f"*) exec git-upload-pack '{hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        env = {
            **os.environ, "GIT_SSH_COMMAND": str(transport),
            "GIT_AUTHOR_NAME": "fixture", "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture", "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        self.git("symbolic-ref", "HEAD", "refs/heads/main")
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        self.git("config", "core.hooksPath", ".git/hooks")
        (self.workspace / ".git/info/exclude").write_text(".specify/\n")
        hook = self.workspace / ".git/hooks/pre-commit"
        hook.write_text("#!/bin/sh\n! git diff --cached --name-only | grep -qx rejected.txt\n")
        hook.chmod(0o755)
        feature = self.workspace / "specs/001-fixture"
        feature.mkdir(parents=True)
        (feature / "tasks.md").write_text(
            "- [ ] T001 Write first.txt\n- [ ] T002 Write second.txt\n"
        )
        self.git("add", "specs")
        self.git("commit", "-q", "-m", "Plan the fixture feature", env=env)
        self.git("push", "-q", "origin", "main", env=env)
        return env, hosted, feature

    def test_unit_lands_when_another_writer_publishes_first(self):
        env, hosted, _ = self.enrolled_feature()
        for workflow, preamble, outcome, comparison in (
            ("owner-sdd", ("source",), "executed", "converge"),
            ("writing", ("draft", "skills_read"), "written", "compare"),
            ("source-transfer", ("transfer", "skills_read", "source_read"), "written", "compare-source"),
            ("mathematical-monograph", ("author", "skills_read"), "written", "check-monograph"),
        ):
            with self.subTest(workflow=workflow):
                result, state = self.flow("start", "--workflow", workflow, f"publish a completed {workflow} unit", env=env)
                self.assertEqual(result.returncode, 0, result.stderr)
                run_id = state["run_id"]
                for verdict in preamble:
                    result, state = self.flow("advance", run_id, state["occurrence_id"], verdict, env=env)
                    self.assertEqual(result.returncode, 0, result.stderr)
                reference = f"references-{workflow}.md"
                with tempfile.TemporaryDirectory() as peer:
                    self.git("clone", "-q", str(hosted), peer)
                    self.git("-C", peer, "config", "core.hooksPath", ".git/hooks")
                    (Path(peer) / reference).write_text("Revised references\n")
                    self.git("-C", peer, "add", reference)
                    self.git("-C", peer, "commit", "-qm", "Correct references", env=env)
                    self.git("-C", peer, "push", "-q", "origin", "main", env=env)
                guard = Path(__file__).resolve().parents[2] / "spec-kit/workflows/git-stage.py"
                hook = self.workspace / ".git/hooks/pre-push"
                hook.write_text(f'#!/bin/sh\ncat > .git/push-refs\nexec python3 "{guard}" guard-push "$2" .git/push-refs\n')
                hook.chmod(0o755)
                article = f"article-{workflow}.md"
                (self.workspace / article).write_text("Completed article\n")
                self.git("add", article)
                run = self.workspace / ".specify/workflows/runs" / run_id
                (run / "commit-message.txt").write_text("Complete the article\n")
                result, state = self.flow("advance", run_id, state["occurrence_id"], outcome, env=env)
                if result.returncode:
                    failure = json.loads((run / "state.json").read_text())
                    self.fail(str(failure["step_results"].get(failure["current_step_id"])) + result.stderr)
                self.assertIn(comparison, state["gate"]["step_id"].split(":"))
                self.assertEqual(self.git("--git-dir", str(hosted), "show", f"main:{article}"), "Completed article")
                self.assertEqual(self.git("--git-dir", str(hosted), "show", f"main:{reference}"), "Revised references")

    def test_workflow_commits_and_pushes_each_task_unit_in_order(self):
        env, hosted, _ = self.enrolled_feature()
        result, state = self.flow("start", "fixture task units", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow("advance", run_id, state["occurrence_id"], "source", env=env)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

        (self.workspace / "rejected.txt").write_text("fails the commit check\n")
        self.git("add", "rejected.txt")
        (run / "commit-message.txt").write_text("T001 Write first.txt\n")
        planned = self.git("rev-parse", "HEAD")
        result, state = self.flow("advance", run_id, state["occurrence_id"], "task_done", env=env)
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertEqual(state["current_step_id"], "git-commit-execute")
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)

        self.git("mv", "rejected.txt", "first.txt")
        result, state = self.flow("resume", run_id, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        first = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(self.git("show", "--format=", "--name-only", first), "first.txt")
        self.assertEqual(self.git("--git-dir", str(hosted), "rev-parse", "main"), first)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

        (self.workspace / "second.txt").write_text("second\n")
        self.git("add", "second.txt")
        (run / "commit-message.txt").write_text("T002 Write second.txt\n")
        result, state = self.flow("advance", run_id, state["occurrence_id"], "executed", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(
            self.git("log", "--format=%s", f"{planned}..HEAD").splitlines(),
            ["T002 Write second.txt", "T001 Write first.txt"],
        )
        self.assertEqual(self.git("--git-dir", str(hosted), "rev-parse", "main"), self.git("rev-parse", "HEAD"))

    def test_landed_task_unit_waits_for_the_next_unit(self):
        env, hosted, _ = self.enrolled_feature()
        result, state = self.flow("start", "fixture landed unit", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow("advance", run_id, state["occurrence_id"], "source", env=env)
        first_gate = state["occurrence_id"]
        planned = self.git("rev-parse", "HEAD")

        (self.workspace / "first.txt").write_text("first\n")
        self.git("add", "first.txt")
        (run / "commit-message.txt").write_text("T001 Write first.txt\n")
        result, state = self.flow("advance", run_id, first_gate, "task_done", env=env)
        self.assertEqual((result.returncode, state["status"]), (0, "paused"), state)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        self.assertNotEqual(state["occurrence_id"], first_gate)
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(self.git("--git-dir", str(hosted), "rev-parse", "main"), self.git("rev-parse", "HEAD"))

    def test_too_large_unit_stops_implementation_until_its_decomposition_completes(self):
        env, hosted, feature = self.enrolled_feature()
        result, state = self.flow("start", "fixture too large unit", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        for verdict in ("source", "task_too_large"):
            result, state = self.flow("advance", run_id, state["occurrence_id"], verdict, env=env)
        self.assertIn("await-decomposition", state["gate"]["step_id"].split(":"), state)
        waiting = state["occurrence_id"]
        planned = self.git("rev-parse", "HEAD")
        result, _ = self.flow("advance", run_id, waiting, "decomposed", env=env)
        self.assertNotEqual(result.returncode, 0)
        bind = ("start", "--workflow", "decompose", "--parent", run_id,
                "--feature", "specs/001-fixture", "--tasks", "T002", "decompose")
        result, _ = self.flow(*bind, env=env)
        self.assertIn("no report of the unit", result.stderr)
        (run / "too-large-T002.md").write_text("T002 did not land: two approaches failed.\n")
        result, planning = self.flow(*bind, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        decomposition = planning["run_id"]
        result, _ = self.flow("advance", run_id, waiting, "decomposed", "--decomposition", decomposition, env=env)
        self.assertNotEqual(result.returncode, 0)

        for verdict in ("decomposed", "accepted"):
            result, planning = self.flow("advance", decomposition, planning["occurrence_id"], verdict, env=env)
        self.assertIn("write-tasks", planning["gate"]["step_id"].split(":"), planning)
        (feature / "tasks.md").write_text(task_document(1, [
            ("T001", " ", "first.txt", [], "Write first.txt", "Read first.txt"),
            ("T003", " ", "second.txt", ["T001"], "Write the header of second.txt", "Read the header"),
            ("T004", " ", "second.txt", ["T003"], "Write the body of second.txt", "Read all of second.txt"),
        ]))
        self.git("add", "specs")
        (self.workspace / ".specify/workflows/runs" / decomposition / "commit-message.txt").write_text(
            "Replace T002 with T003 and T004\n"
        )
        result, planning = self.flow("advance", decomposition, planning["occurrence_id"], "written", env=env)
        self.assertEqual((result.returncode, planning["status"]), (0, "completed"), planning)
        replaced = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(self.git("show", "--format=", "--name-only", replaced), "specs/001-fixture/tasks.md")
        self.assertEqual(self.git("--git-dir", str(hosted), "rev-parse", "main"), replaced)

        result, state = self.flow("advance", run_id, waiting, "decomposed", "--decomposition", decomposition, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

    def test_reviewed_planning_flaw_ends_the_implementing_run_for_a_revise_successor(self):
        feature = self.workspace / "specs/001-fixture"
        feature.mkdir(parents=True)
        (feature / "tasks.md").write_text("- [ ] T001 Meet an acceptance that cannot hold\n")
        identity = "fixture unreachable acceptance"
        result, state = self.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        for verdict in ("source", "task_too_large"):
            result, state = self.flow("advance", run_id, state["occurrence_id"], verdict)
        run = self.workspace / ".specify/workflows/runs" / run_id
        (run / "too-large-T001.md").write_text("T001 did not land: its acceptance contradicts itself.\n")
        result, planning = self.flow(
            "start", "--workflow", "decompose", "--parent", run_id,
            "--feature", "specs/001-fixture", "--tasks", "T001", "decompose",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        for verdict in ("planning_flaw", "accepted"):
            result, planning = self.flow("advance", planning["run_id"], planning["occurrence_id"], verdict)
        self.assertEqual((result.returncode, planning["status"]), (0, "completed"), planning)
        self.assertEqual((feature / "tasks.md").read_text(), "- [ ] T001 Meet an acceptance that cannot hold\n")
        result, _ = self.flow("advance", run_id, state["occurrence_id"], "decomposed", "--decomposition", planning["run_id"])
        self.assertNotEqual(result.returncode, 0)
        result, state = self.flow("advance", run_id, state["occurrence_id"], "planning_flaw", "--decomposition", planning["run_id"])
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertEqual(state["current_step_id"], "task-planning-flaw-failure")
        result, successor = self.flow("start", "--supersede", run_id, identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(successor["supersedes"], run_id)
        self.assertIn("intake", successor["gate"]["step_id"].split(":"), successor)

    def test_hourly_reselects_after_invalid_assignment_without_completing(self):
        def invoke(*args):
            result = subprocess.run(
                ["speckit-flow", *args], cwd=self.workspace,
                capture_output=True, text=True, timeout=30,
            )
            return result, json.loads(result.stdout)

        result, state = invoke("start", "--workflow", "hourly-github-implementation", "fixture hourly delivery")
        self.assertEqual(result.returncode, 0, result.stderr)
        directory = self.workspace / ".specify/workflows/runs" / state["run_id"]
        (directory / "request.md").write_text("Test-only assignment: complete one issue.\n")

        def advance(stage, outcome):
            nonlocal state
            self.assertIn(stage, state["gate"]["step_id"].split(":"), state)
            (directory / "work.md").write_text(
                f"Occurrence: {state['occurrence_id']}\nOutcome: {outcome}\n"
                "Test-only transition: no assignment or publication supplied.\n"
            )
            result, state = invoke("advance", state["run_id"], state["occurrence_id"], outcome)
            return result

        self.assertEqual(advance("recover", "ready").returncode, 0)
        self.assertEqual(advance("select", "selected").returncode, 0)
        self.assertEqual(advance("reselect", "retry").returncode, 0)
        self.assertIn("select", state["gate"]["step_id"].split(":"))
        self.assertEqual(state["status"], "paused")
        self.assertFalse((directory / "bound.json").exists())
        self.assertEqual(advance("select", "exhausted").returncode, 1)
        self.assertEqual(state["status"], "failed")
        self.assertEqual(state["current_step_id"], "hourly-delivery-not-complete")

    def test_native_start_and_next_return_the_retry_gate(self):
        workspace = self.workspace
        completed = subprocess.run(
            ["speckit-flow", "start", "fixture/project#827"],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        state = json.loads(completed.stdout)
        self.assertIsInstance(state["run_id"], str)
        self.assertEqual(state["status"], "paused")
        continued = subprocess.run(
            ["speckit-flow", "next", str(state["run_id"])],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(continued.returncode, 0, continued.stderr)
        current = json.loads(continued.stdout)
        self.assertIn("reject", current["gate"]["options"])
        completed = subprocess.run(
            [
                "speckit-flow",
                "advance",
                state["run_id"],
                current["occurrence_id"],
                "reject",
            ],
            capture_output=True,
            text=True,
            check=False,
            cwd=workspace,
            timeout=30,
        )
        self.assertEqual(completed.returncode, 0, completed.stderr)
        self.assertEqual(json.loads(completed.stdout)["status"], "paused")


if __name__ == "__main__":
    unittest.main()
