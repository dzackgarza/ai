import hashlib
import json
import os
import re
import shutil
import subprocess
import unittest
import tempfile
import time
from clerk_fixture import observations, observe_route
from pathlib import Path

import clerk_fixture

from task_fixture import fixture_commission, task_document, write_commit

REPOSITORY = Path(__file__).resolve().parents[2]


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

    def reach_audit_gate(self):
        tools = self.workspace / "native-tools"
        tools.mkdir()
        for name in ("speckit-flow", "specify", "uv", "python3", "git", "sh", "bash", "sha256sum", "date"):
            if name == "speckit-flow":
                executable = REPOSITORY / "scripts/speckit-flow"
                self.assertTrue(executable.is_file(), executable)
            else:
                found = shutil.which(name)
                self.assertIsNotNone(
                    found, f"Required native command is unavailable: {name}"
                )
                executable = Path(found).resolve()
            (tools / name).symlink_to(executable)
        env = {
            **os.environ,
            "PATH": str(tools),
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        env.pop("GIT_INDEX_FILE", None)
        env.pop("SPECKIT_GIT_RUN", None)
        env.pop("SPECKIT_GIT_STEP", None)
        env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
        self.assertIsNone(shutil.which("codex", path=env["PATH"]))
        self.commission(
            "fixture native subagent contribution review", "owner-sdd", env=env
        )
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
            observe_route(self.workspace, ("advance", state["run_id"], state["occurrence_id"], result))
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
            set(state["gate"]["options"]),
            {"aligned", "tasks_appended", "reject"},
        )
        return env, state

    def test_convergence_reaches_audit_gate_without_codex_cli(self):
        self.reach_audit_gate()

    def design_gate(self):
        place = Path(tempfile.mkdtemp(prefix="c-"))
        self.addCleanup(shutil.rmtree, place)
        register = place / "c"
        self.workflow_env = clerk_fixture.establish(register)
        env = {**os.environ, **self.workflow_env, "SPECIFY_INIT_DIR": str(self.workspace)}
        self.register = register
        definitions, self.programs = clerk_fixture.definitions(register)
        env["SPECKIT_DEFINITIONS"] = str(definitions)
        env["GIT_ALLOW_PROTOCOL"] = "file"

        def flow(*arguments):
            return clerk_fixture.flow(register, self.workspace, env, *arguments)

        def advance(result):
            nonlocal state
            arguments = ("advance", run, state["occurrence_id"], result)
            observe_route(self.workspace, arguments)
            advanced = flow(*arguments)
            if advanced.returncode == 0:
                state = json.loads(advanced.stdout)
            return advanced

        def refusal(result):
            return clerk_fixture.fixture("refusal", run, result, workspace=self.workspace, env=env)

        self.commission("fixture reviewed design", "owner-sdd", env=env)
        for arguments in (
            ("config", "core.hooksPath", ".git/hooks"),
            ("config", "user.name", "Fixture"),
            ("config", "user.email", "fixture@example.invalid"),
            ("remote", "add", "origin", "https://github.com/dzackgarza/fixture"),
            ("commit", "-q", "--allow-empty", "--no-verify", "-m", "Before"),
        ):
            subprocess.run(["git", *arguments], cwd=self.workspace, check=True)
        started = flow("start", "fixture reviewed design")
        self.assertEqual(started.returncode, 0, started.stderr)
        state = json.loads(started.stdout)
        run = state["run_id"]
        for result in ("analyze", "implement", "framed", "proposed"):
            advanced = advance(result)
            self.assertEqual(advanced.returncode, 0, advanced.stdout + advanced.stderr)
        self.assertEqual(json.loads(advanced.stdout)["current_step_id"].split(":")[-1], "review-product-design")

        return run, register, env, advance, refusal

    def test_signed_markdown_design_survives_the_json_migration(self):
        run, register, env, advance, refusal = self.design_gate()
        directory = self.workspace / ".specify/workflows/runs" / run
        request = directory / "request.md"
        design = directory / "product-design.md"
        log = directory / "product.json"
        messages = (directory / "request.jsonl").read_text().splitlines()
        request.write_text("\n".join(json.loads(row)["text"] for row in messages))
        for number in range(1, 4):
            verdict = "aligned" if number == 3 else "tasks_appended"
            clerk_fixture.prepare(register, self.workspace, run, verdict, f"Design {number}.")
            requirement = {"requirement": "One reader", "source": "issue", "path": design.name,
                           "status": "met" if number == 3 else "unmet"}
            clerk_fixture.answer(register, answer={"verdict": verdict, "findings": [], "requirements": [requirement]})
            subject = {
                "phase": "design", "repository": "dzackgarza/fixture", "runs": [run],
                "unit": "fixture reviewed design", "revision": None, "commits": None,
                "authority": ["fixture reviewed design", "https://github.com/dzackgarza/fixture/issues/1"],
                "policies": [], "request": hashlib.sha256(request.read_bytes()).hexdigest(),
                "withheld": [request.name], "files": {design.name: hashlib.sha256(design.read_bytes()).hexdigest()},
            }
            filed = clerk_fixture.file(register, "counter", "request", {
                "subject": subject, "files": {design.name: design.read_text()},
            }, env)
            self.assertEqual(filed.returncode, 0, filed.stderr)

        before = clerk_fixture.entries(register)
        self.assertEqual([e["outcome"] for e in before if e["form"] == "review"],
                         ["adverse"] * 4 + ["aligned"] * 2)
        reviewed = clerk_fixture.flow(register, self.workspace, env, "review", run)
        self.assertEqual(reviewed.returncode, 0, reviewed.stderr)
        result = json.loads(reviewed.stdout)
        self.assertEqual((result["request"], result["outcome"]), (int(filed.stdout), "aligned"))
        for path in (request, design):
            original = path.read_text()
            path.write_text(original + "Changed.\n")
            self.assertIn("no review of the present documents", refusal("accepted"))
            path.write_text(original)
        original, signed = log.read_text(), design.read_text()
        clerk_fixture.prepare(register, self.workspace, run, text="Changed after review.")
        design.write_text(signed)
        self.assertIn("no review of the present documents", refusal("accepted"))
        log.write_text(original)
        accepted = advance("accepted")
        self.assertEqual(accepted.returncode, 0, accepted.stderr)
        self.assertEqual(clerk_fixture.entries(register), before)

    def test_third_adverse_design_review_fixes_the_exit(self):
        run, register, env, advance, refusal = self.design_gate()
        for number in range(1, 4):
            filed = clerk_fixture.design(register, self.workspace, run, env, "tasks_appended", f"Version {number}.")
            self.assertEqual(filed.returncode, 0, filed.stderr)
            expected = "redesign" if number < 3 else "not_converged"
            self.assertTrue(json.loads(filed.stdout)["next"].endswith(" " + expected), filed.stdout)
            if number < 3:
                self.assertIn("redesign", refusal("not_converged"))
        self.assertIn("not_converged", advance("redesign").stderr)
        self.assertIn("not_converged", refusal("accepted"))
        before = clerk_fixture.entries(register)
        last = [entry["subject"] for entry in before if entry["form"] == "request"][-1]
        changed = {"product.json": hashlib.sha256(b"[]").hexdigest()}
        for runs in ([run], ["cccc1234", run]):
            fourth = clerk_fixture.file(register, "worker", "request", {
                "subject": {**last, "runs": runs, "files": changed}, "files": {"product.json": "[]"}
            })
            self.assertNotEqual(fourth.returncode, 0)
            self.assertIn("already has 3 requests", fourth.stderr)
        again = clerk_fixture.design(register, self.workspace, run, env, "tasks_appended", "Corrected inventory.")
        self.assertEqual(again.returncode, 0, again.stderr)
        self.assertTrue(json.loads(again.stdout)["next"].endswith(" not_converged"))
        self.assertEqual(clerk_fixture.entries(register), before)
        closed = advance("not_converged")
        self.assertEqual(closed.returncode, 0, closed.stderr)
        self.assertNotIn("review-product-design", json.loads(closed.stdout)["current_step_id"])

    def test_the_gates_of_design_specification_and_plan_read_only_the_register(self):
        run, register, env, advance, refusal = self.design_gate()
        directory = self.workspace / ".specify/workflows/runs" / run
        design = directory / "product.json"
        self.assertIn(f"speckit-flow review {run}", advance("accepted").stderr)
        self.assertIn("0 finished reviews", refusal("not_converged"))

        private = "The owner wants this for a talk that nobody outside the group knows about yet."
        with (directory / "request.jsonl").open("a") as request:
            print(json.dumps({"kind": "message", "text": private}), file=request)
        quoted = clerk_fixture.design(register, self.workspace, run, env, text=private)
        self.assertIn("repeats a line of request.jsonl", quoted.stderr, quoted.stdout)
        self.assertEqual(clerk_fixture.entries(register), [])

        for number in range(1, 4):
            filed = clerk_fixture.design(register, self.workspace, run, env, "aligned" if number == 3 else
                "tasks_appended", f"Version {number}.")
            self.assertEqual(json.loads(filed.stdout)["outcome"], "aligned" if number == 3 else "adverse", filed.stderr)
            if number == 1:
                self.assertIn("was adverse", refusal("accepted"))
        subject = clerk_fixture.entries(register)[0]["subject"]
        self.assertEqual((subject["phase"], list(subject["files"])), ("design", ["product.json"]))
        self.assertEqual(subject["withheld"], ["request.jsonl"])

        reviewed = design.read_text()
        self.assertIn("aligned", refusal("not_converged"))
        self.assertIn("aligned", refusal("redesign"))
        clerk_fixture.prepare(register, self.workspace, run, text="Later.")
        self.assertIn("no review of the present documents", refusal("accepted"))
        design.write_text(reviewed)
        accepted = advance("accepted")
        self.assertEqual(accepted.returncode, 0, accepted.stdout + accepted.stderr)
        self.assertNotIn("review-product-design", json.loads(accepted.stdout)["current_step_id"])

        specification = self.workspace / "specs/001-fixture/spec.json"
        specification.parent.mkdir(parents=True)
        plan = clerk_fixture.fixture("plan")
        spec = {key: plan[key] for key in ("feature", "title", "issue", "requirements")}
        spec["schema_version"] = "speckit.spec.v1"
        specification.write_text(json.dumps(spec))
        (specification.parent / "plan.json").write_text(json.dumps(plan))
        for arguments in (("add", "specs"), ("commit", "-q", "--no-verify", "-m", "Specify")):
            subprocess.run(["git", *arguments], cwd=self.workspace, check=True)
        (directory / "feature.json").write_text(json.dumps({"feature_directory": "specs/001-fixture"}))
        retained = advance("retained")
        self.assertEqual(json.loads(retained.stdout)["current_step_id"].split(":")[-1], "review-specification", retained.stderr)
        self.assertIn("no review of the present documents", advance("aligned").stderr)
        self.assertIn("no review of the present documents", refusal("aligned_replan"))
        self.assertIn("0 finished reviews", refusal("not_converged"))
        filed = clerk_fixture.design(register, self.workspace, run, env, text=None)
        self.assertEqual(json.loads(filed.stdout)["outcome"], "aligned", filed.stderr)
        self.assertEqual([entry["subject"]["phase"] for entry in clerk_fixture.entries(register) if "subject" in entry],
            ["design"] * 3 + ["spec"])
        specification.write_text(json.dumps({**spec, "title": "The fixture has two readers."}))
        self.assertIn("no review of the present documents", refusal("aligned"))
        specification.write_text(json.dumps(spec))
        aligned = advance("aligned_replan")
        self.assertEqual(json.loads(aligned.stdout)["current_step_id"].split(":")[-1], "plan", aligned.stdout)

        retained = advance("retained")
        self.assertEqual(json.loads(retained.stdout)["current_step_id"].split(":")[-1], "review-plan", retained.stderr)
        clerk_fixture.fixture("planning", run, workspace=self.workspace, env=env)
        self.assertIn("no review of the present documents", advance("approve").stderr)
        filed = clerk_fixture.design(register, self.workspace, run, env, text=None)
        self.assertEqual(json.loads(filed.stdout)["outcome"], "aligned", filed.stderr)
        subject = [entry["subject"] for entry in clerk_fixture.entries(register) if "subject" in entry][-1]
        self.assertEqual((subject["phase"], sorted(subject["files"])), ("plan", ["plan.json", "product.json", "spec.json"]))
        approved = advance("approve")
        self.assertEqual(json.loads(approved.stdout)["current_step_id"], "git-push-plan", approved.stderr)

    def test_a_supervisor_passes_its_gates_with_statements_that_the_clerk_filed(self):
        place = Path(tempfile.mkdtemp(prefix="c-"))
        self.addCleanup(shutil.rmtree, place)
        register = place / "c"
        env = {**os.environ, **clerk_fixture.establish(register), "SPECIFY_INIT_DIR": str(self.workspace)}

        def flow(*arguments, **stated):
            return subprocess.run([clerk_fixture.BINARY, "speckit", *arguments], cwd=self.workspace, env=env,
                input=json.dumps(stated), capture_output=True, text=True, timeout=60)

        def advance(result):
            state = json.loads(flow("next", run).stdout)
            return flow("advance", run, state["occurrence_id"], result)

        def reached(done):
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
            return json.loads(done.stdout)["gate"]["step_id"].split(":")

        for arguments in (("config", "user.name", "Fixture"), ("config", "user.email", "fixture@example.invalid"),
                ("remote", "add", "origin", "https://github.com/dzackgarza/fixture"),
                ("commit", "-q", "--allow-empty", "--no-verify", "-m", "Before")):
            subprocess.run(["git", *arguments], cwd=self.workspace, check=True)
        clerk_fixture.published(register, self.workspace)

        def work(name):
            (self.workspace / name).write_text("Done.\n")
            for arguments in (("add", name), ("commit", "-qm", f"Add {name}\n\nSpec-Kit-Run: worker", "--no-verify")):
                subprocess.run(["git", *arguments], cwd=self.workspace, check=True)
            clerk_fixture.published(register, self.workspace)
            return subprocess.run(["git", "rev-parse", "HEAD"], cwd=self.workspace, check=True, capture_output=True,
                text=True).stdout.strip()
        run = json.loads(flow("start", "--workflow", "drive-agent", "fixture session").stdout)["run_id"]
        visit = {"reason": "tick", "read": ["the diff"], "findings": [], "actions": [], "unread": []}
        opening = {"repository": "dzackgarza/fixture", "branch": "main", "writers": []}

        self.assertIn(f"speckit-flow file {run}", advance("grounded").stderr)
        self.assertNotEqual(flow("file", run, **visit).returncode, 0)
        filed = json.loads(flow("file", run, **opening).stdout)
        self.assertEqual((filed["kind"], filed["run"]), ("supervision-opening", run))
        self.assertIn("brief", reached(advance("grounded")))
        self.assertIn("takes no statement", flow("file", run, **visit).stderr)
        for result, gate in (("briefed", "launch"), ("launched", "await"), ("woken", "look")):
            self.assertIn(gate, reached(advance(result)))
        for ending, gate in (("session_ended", "await"), (None, "settle")):
            self.assertIn("no supervision-visit", advance("looked").stderr)
            self.assertEqual(flow("file", run, **visit).returncode, 0)
            self.assertIn(gate, reached(advance("looked")))
            if ending:
                self.assertIn("look", reached(advance(ending)))
        self.assertIn("no supervision-settlement", advance("settled").stderr)

        def settle():
            return json.loads(flow("file", run, open=["T002 is unfinished"], next="Continue T002.").stdout)

        self.assertEqual(settle()["commits"], [])
        self.assertIn("left no commit", advance("settled").stderr)
        revision = work("one.txt")
        self.assertEqual(settle()["commits"], [{"commit": revision, "outcome": "not reviewed"}])
        self.assertIn(f"Without an accepted review: {revision}", advance("settled").stderr)
        subject = {"phase": "contribution", "repository": "dzackgarza/fixture", "runs": ["worker"], "unit": "T001",
            "revision": revision, "commits": None, "authority": ["https://github.com/dzackgarza/fixture/issues/1"],
            "policies": [], "request": None, "files": {}, "withheld": []}
        filed = clerk_fixture.file(register, "worker", "request", {"subject": subject, "files": {}})
        self.assertEqual(filed.returncode, 0, filed.stderr)
        requirement = {"requirement": "One file", "source": "issue", "status": "met", "path": "one.txt"}
        clerk_fixture.answer(register, answer={"verdict": "aligned", "findings": [], "requirements": [requirement]})
        subprocess.run([register / "reviewer", filed.stdout.strip()], check=True, env=env, capture_output=True)
        self.assertIn("Without an accepted review", advance("settled").stderr)
        self.assertEqual(settle()["commits"][0]["outcome"], "aligned")
        self.assertEqual(json.loads(advance("settled").stdout)["status"], "completed")

    def test_the_contribution_gate_reads_only_the_register(self):
        place = Path(tempfile.mkdtemp(prefix="c-"))
        self.addCleanup(shutil.rmtree, place)
        env = {**os.environ, **clerk_fixture.establish(place / "c"), "SPECIFY_INIT_DIR": str(self.workspace)}
        bare = place / "c/github/dzackgarza/fixture"

        def git(*arguments):
            identity = ["-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid"]
            return subprocess.run(
                ["git", *identity, *arguments], cwd=self.workspace, check=True, capture_output=True, text=True
            ).stdout.strip()

        def commit(content):
            (self.workspace / "a.txt").write_text(content)
            git("add", "a.txt")
            git("commit", "-qm", content)

        def flow(*arguments):
            return subprocess.run(
                [clerk_fixture.BINARY, "speckit", *arguments],
                cwd=self.workspace, env=env, capture_output=True, text=True, timeout=60,
            )

        def answer(verdict, status):
            clerk_fixture.answer(place / "c", answer={
                "verdict": verdict, "findings": [], "requirements": [
                    {"requirement": "a.txt is corrected", "source": "issue", "status": status, "path": "a.txt"}
                ],
            })

        subprocess.run(["git", "init", "-q", "--bare", bare], check=True)
        (self.workspace / ".git/info/exclude").write_text(".specify/\nnative-tools/\n")
        git("config", "core.hooksPath", ".git/hooks")
        subprocess.run(
            ["git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
             "commit", "-q", "--allow-empty", "-m", "Before"],
            cwd=self.workspace, check=True,
            env={**os.environ, "GIT_COMMITTER_DATE": "2020-01-01T00:00:00Z"},
        )
        _, state = self.reach_audit_gate()
        git("remote", "add", "origin", "https://github.com/dzackgarza/fixture")
        run, occurrence = state["run_id"], state["occurrence_id"]
        commit("first")

        typed = flow("advance", run, occurrence, "aligned")
        self.assertNotEqual(typed.returncode, 0)
        self.assertIn(f"speckit-flow review {run}", typed.stderr)
        self.assertNotEqual(flow("advance", run, occurrence, "findings_applied").returncode, 0)

        answer("aligned", "met")
        local = flow("review", run)
        self.assertNotEqual(local.returncode, 0)
        self.assertIn("Push the branch", local.stderr)

        answer("aligned", "unmet")
        git("push", "-q", str(bare), "HEAD:refs/heads/work")
        adverse = flow("review", run)
        self.assertEqual(adverse.returncode, 0, adverse.stderr)
        self.assertEqual(json.loads(adverse.stdout)["outcome"], "adverse")
        refused = flow("advance", run, occurrence, "aligned")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("was adverse", refused.stderr)

        answer("aligned", "met")
        self.assertEqual(json.loads(flow("review", run).stdout)["outcome"], "adverse")

        commit("second")
        git("push", "-q", str(bare), "HEAD:refs/heads/work")
        accepted = flow("review", run)
        self.assertEqual(json.loads(accepted.stdout)["outcome"], "aligned", accepted.stderr)
        self.assertEqual(clerk_fixture.entries(place / "c")[3]["earlier"], [1])

        commit("third")
        later = flow("advance", run, occurrence, "aligned")
        self.assertNotEqual(later.returncode, 0)
        self.assertIn("no review of the present contribution", later.stderr)
        git("reset", "-q", "--hard", "HEAD^")

        (self.workspace / "a.txt").write_text("staged")
        git("add", "a.txt")
        staged = flow("advance", run, occurrence, "aligned")
        self.assertIn("did not read", staged.stderr)
        git("reset", "-q", "--hard")

        done = flow("advance", run, occurrence, "aligned")
        reached = json.loads(done.stdout)["current_step_id"]
        self.assertEqual(reached, "git-push-audit-contribution", done.stdout + done.stderr)

        def publish():
            step = {"SPECKIT_GIT_RUN": run, "SPECKIT_GIT_STEP": "git-push-audit-contribution"}
            return subprocess.run(
                [clerk_fixture.BINARY, "stage", "push"],
                cwd=self.workspace, env={**env, **step}, capture_output=True, text=True, timeout=60,
            )

        self.assertEqual(publish().returncode, 0)
        commit("fourth")
        unread = publish()
        self.assertNotEqual(unread.returncode, 0)
        self.assertIn("no review of the present contribution", unread.stderr)
        git("reset", "-q", "--hard", "HEAD^")

        entry = place / "c/register/entries/000002.json"
        entry.write_text(entry.read_text().replace('"adverse"', '"aligned"'))
        for edited in (flow("review", run), publish()):
            self.assertNotEqual(edited.returncode, 0)
            self.assertIn("no gate reads this register", edited.stderr)

    def test_exhausted_writing_run_requires_linked_successor(self):
        self.exhausted_run_requires_linked_successor("writing", "draft", "skills_read")

    def test_exhausted_source_transfer_run_requires_linked_successor(self):
        self.exhausted_run_requires_linked_successor("source-transfer", "transfer", "skills_read", "source_read")

    def test_exhausted_monograph_run_requires_linked_successor(self):
        self.exhausted_run_requires_linked_successor("mathematical-monograph", "author", "skills_read")

    def exhausted_run_requires_linked_successor(self, workflow, *preamble):
        """Two rounds exhaust the loop like ten, and each answer costs seconds."""
        identity = f"repair a {workflow} manuscript"
        self.commission(identity, workflow)
        source, definitions = REPOSITORY / "spec-kit/workflows", self.workspace / "definitions"
        (definitions / "formal").mkdir(parents=True)
        for file in (*source.glob("*"), *source.glob("formal/*")):
            if file.name != "formal":
                (definitions / file.relative_to(source)).symlink_to(file)
        text = (source / f"{workflow}.yml").read_text()
        shortened = text.replace("max_iterations: 10", "max_iterations: 2")
        self.assertNotEqual(shortened, text)
        manifest = (source / "formal/manifest.json").read_text()
        for name, content in (
            (f"{workflow}.yml", shortened),
            ("formal/manifest.json", manifest.replace(*(hashlib.sha256(t.encode()).hexdigest() for t in (text, shortened)))),
        ):
            (definitions / name).unlink()
            (definitions / name).write_text(content)
        started = subprocess.run(
            [source / "formal/.lake/build/bin/flow", "speckit", "start", "--workflow", workflow, identity],
            cwd=self.workspace, env={**os.environ, "SPECKIT_DEFINITIONS": str(definitions)},
            capture_output=True, text=True, timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stderr)
        state = json.loads(started.stdout)
        predecessor = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / predecessor
        original = (run / "workflow.yml").read_bytes()
        (run / "request.md").write_text(
            "Original acceptance: correct the manuscript.\n"
        )
        for verdict in (*preamble, *(["written", "tasks_appended"] * 2)):
            result, state = self.flow(
                "advance", predecessor, state["occurrence_id"], verdict
            )
            self.assertIsNotNone(state, result.stderr)
        self.assertEqual((result.returncode, state["status"]), (1, "failed"))
        self.assertEqual(
            state["current_step_id"], f"{workflow}-not-complete-failure"
        )
        result, state = self.flow("start", "--workflow", workflow, identity)
        self.assertEqual((result.returncode, state["run_id"]), (1, predecessor))
        other = "source-transfer" if workflow == "writing" else "writing"
        result, _ = self.flow(
            "start", "--workflow", other, "--supersede", predecessor, identity
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        result, successor = self.flow(
            "start",
            "--workflow",
            workflow,
            "--supersede",
            predecessor,
            identity,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(successor["supersedes"], predecessor)
        self.assertNotEqual(successor["run_id"], predecessor)
        result, recovered = self.flow("next", predecessor)
        self.assertEqual(recovered["run_id"], successor["run_id"])
        result, recovered = self.flow(
            "start",
            "--workflow",
            workflow,
            "--supersede",
            predecessor,
            identity,
        )
        self.assertEqual(recovered["run_id"], successor["run_id"])
        self.assertEqual(
            (run / "request.md").read_text(),
            "Original acceptance: correct the manuscript.\n",
        )
        self.assertEqual((run / "workflow.yml").read_bytes(), original)

    def test_an_unfinished_step_is_answered_with_not_done_and_a_successor_takes_the_work_up(self):
        identity = "repair a writing manuscript"
        self.commission(identity, "writing")
        result, state = self.flow("start", "--workflow", "writing", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("advance", state["run_id"], state["occurrence_id"], "draft")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("not_done", state["gate"]["options"])
        predecessor = state["run_id"]
        result, state = self.flow("advance", predecessor, state["occurrence_id"], "not_done")
        self.assertEqual((result.returncode, state["status"]), (1, "failed"))
        self.assertEqual(state["current_step_id"], "read-skills-not-done-failure")
        result, successor = self.flow(
            "start", "--workflow", "writing", "--supersede", predecessor, identity
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(successor["supersedes"], predecessor)

    def test_run_whose_native_step_repeats_its_failure_gets_a_linked_successor(self):
        env, _, _ = self.enrolled_feature()
        identity = "fixture repeated failure"
        self.commission(identity, "owner-sdd", env=env)
        result, state = self.flow("start", identity, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        predecessor = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / predecessor
        result, state = self.flow(
            "advance", predecessor, state["occurrence_id"], "source", env=env
        )
        (self.workspace / "rejected.txt").write_text("fails the commit check\n")
        self.git("add", "rejected.txt")
        write_commit(run, "T001 Write first.txt", ["rejected.txt"])
        result, state = self.flow(
            "advance", predecessor, state["occurrence_id"], "task_done", env=env
        )
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        succeed = ("start", "--workflow", "owner-sdd", "--supersede", predecessor)
        result, _ = self.flow(*succeed, identity, env=env)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        for _ in range(2):
            result, state = self.flow("resume", predecessor, env=env)
            self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        result, successor = self.flow(*succeed, identity, env=env)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(successor["supersedes"], predecessor)
        result, recovered = self.flow("next", predecessor, env=env)
        self.assertEqual(recovered["run_id"], successor["run_id"])

    def test_the_recorded_observations_select_the_intake_route(self):
        identity = "route an assignment"
        self.commission(identity, "owner-sdd")
        result, state = self.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        record = self.workspace / ".specify/workflows/runs" / state["run_id"] / "intake.json"

        def advance(route):
            return subprocess.run(
                ["speckit-flow", "advance", state["run_id"], state["occurrence_id"], route],
                cwd=self.workspace, env=self.environment(), capture_output=True, text=True, timeout=30,
            )

        self.assertIn("Record the intake observations", advance("source").stderr)
        record.write_text(json.dumps({**observations("source"), "defect": True}))
        self.assertIn("select bug, not source", advance("source").stderr)
        record.write_text(json.dumps({**observations("plan"), "tasks": "stale"}))
        self.assertIn("select plan, not tasks", advance("tasks").stderr)
        record.write_text(json.dumps({"defect": True}))
        self.assertIn("intake.json", advance("bug").stderr)
        record.write_text(json.dumps(observations("source")))
        self.assertEqual(advance("source").returncode, 0)

    def test_a_blocked_run_gets_a_successor_after_the_hold_bound(self):
        for workflow in ("drive-agent", "writing"):
            with self.subTest(workflow=workflow):
                identity = f"held {workflow} assignment"
                if workflow == "writing":
                    self.commission(identity, workflow)
                result, state = self.flow("start", "--workflow", workflow, identity)
                self.assertEqual(result.returncode, 0, result.stderr)
                held = state["run_id"]
                result, _ = self.flow("block", held, state["occurrence_id"], "The owner is absent")
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                succeed = ("start", "--workflow", workflow, "--supersede", held, identity)
                if workflow == "writing":
                    result, _ = self.flow(*succeed)
                    self.assertEqual(result.returncode, 1, result.stdout)
                    self.assertIn("speckit-flow unblock", result.stderr)
                stated = self.workspace / ".specify/workflows/runs" / held / "state.json"
                old = time.time() - 86400 - 60
                os.utime(stated, (old, old))
                result, successor = self.flow(*succeed)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                self.assertEqual(successor["supersedes"], held)

    def test_an_aborted_coordination_run_gets_a_successor(self):
        identity = "fleet:wake"
        result, state = self.flow("start", "--workflow", "drive-agent", identity)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        ended = state["run_id"]
        succeed = ("start", "--workflow", "drive-agent", "--supersede", ended, identity)
        result, _ = self.flow(*succeed)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(f"speckit-flow next {ended}", result.stderr)
        stated = self.workspace / ".specify/workflows/runs" / ended / "state.json"
        stated.write_text(json.dumps({**json.loads(stated.read_text()), "status": "aborted"}))
        result, successor = self.flow(*succeed)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(successor["supersedes"], ended)

    def test_next_names_the_command_that_carries_each_state_on(self):
        result, state = self.flow("start", "--workflow", "drive-agent", "fleet:wake")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run = state["run_id"]
        stated = self.workspace / ".specify/workflows/runs" / run / "state.json"
        step = json.loads(stated.read_text())["current_step_id"]

        def become(status):
            stated.write_text(json.dumps({**json.loads(stated.read_text()), "status": status}))

        def offered(name):
            result, state = self.flow("next", run)
            self.assertEqual(state["next_command"][:2], ["speckit-flow", name], result.stdout + result.stderr)
            return state["next_command"][1:]

        def carry(name):
            result, state = self.flow(*offered(name))
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            return state

        self.assertEqual(offered("advance")[2], state["occurrence_id"])
        self.assertEqual(self.flow("block", run, state["occurrence_id"], "The owner is absent")[0].returncode, 0)
        result, _ = self.flow("advance", run, state["occurrence_id"], state["gate"]["options"][0])
        self.assertIn("speckit-flow unblock", result.stderr)
        carry("unblock")
        offered("advance")
        for status in ("running", "created"):
            with self.subTest(status=status):
                become(status)
                self.assertEqual(carry("resume")["status"], "paused")
                offered("advance")
        become("failed")
        offered("resume")
        self.flow("block", run, step, "The service is absent")
        self.assertIn("speckit-flow unblock", self.flow("resume", run)[0].stderr)
        carry("unblock")
        self.assertEqual(carry("resume")["status"], "paused")
        become("aborted")
        self.assertEqual(carry("start")["supersedes"], run)

    def test_a_writing_run_at_intake_passes_to_the_workflow_its_intake_names(self):
        identity = "transfer a supplied manuscript"
        investigation = self.commission(identity, "writing")
        result, state = self.flow("start", "--workflow", "writing", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        predecessor = state["run_id"]
        result, state = self.flow(
            "advance", predecessor, state["occurrence_id"], "reject"
        )
        self.assertEqual(
            (state["status"], state["current_step_id"]), ("paused", "intake")
        )
        self.commission(identity, "source-transfer", investigation=investigation)
        result, successor = self.flow(
            "start",
            "--workflow",
            "source-transfer",
            "--supersede",
            predecessor,
            identity,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            (successor["workflow_id"], successor["supersedes"]),
            ("source-transfer", predecessor),
        )
        result, recovered = self.flow("next", predecessor)
        self.assertEqual(recovered["run_id"], successor["run_id"])

    def commission(self, identity, workflow, env=None, investigation=None):
        issue = (
            identity
            if re.fullmatch(r"[a-z0-9_.-]+/[a-z0-9_.-]+#[1-9][0-9]*", identity)
            else "dzackgarza/fixture#1"
        )
        if investigation is None:
            result, started = self.flow(
                "start", "--workflow", "systemic-investigation", identity, env=env
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            investigation = started["run_id"]
        remote = subprocess.run(
            ["git", "remote", "get-url", "origin"],
            cwd=self.workspace,
            capture_output=True,
            text=True,
        )
        slug_match = re.search(
            r"github\.com[:/]([\w.-]+/[\w.-]+?)(?:\.git)?$", remote.stdout.strip()
        )
        native_git = (
            subprocess.run(
                ["git", "config", "--get", "--bool", "speckit.nativeGit"],
                cwd=self.workspace,
                capture_output=True,
                text=True,
            ).stdout.strip()
            == "true"
        )
        if (
            slug_match
            and slug_match[1].lower().startswith("dzackgarza/")
            and native_git
        ):
            delivery = {
                "kind": "native-main",
                "remote": "origin",
                "ref": "refs/heads/main",
            }
        else:
            delivery = {"kind": "existing-workflow-delivery", "workflow": workflow}
        sealed = fixture_commission(
            investigation_run=investigation,
            issue=issue,
            workflow=workflow,
            checkout=self.workspace.resolve(),
            route={
                "kind": "start",
                "workflow": workflow,
                "work_unit": issue,
                "feature": None,
                "tasks": [],
            },
            delivery=delivery,
        )
        directory = self.workspace / ".specify/workflows/runs" / investigation
        (directory / "commission.json").write_text(
            json.dumps(sealed, sort_keys=True) + "\n"
        )
        (directory / "invalidation.json").unlink(missing_ok=True)
        return investigation

    def environment(self, env=None):
        if not hasattr(self, "programs"):
            place = Path(tempfile.mkdtemp(prefix="c-"))
            self.addCleanup(shutil.rmtree, place)
            self.register = place / "c"
            self.workflow_env = clerk_fixture.establish(self.register)
            _, self.programs = clerk_fixture.definitions(self.register)
        merged = {**os.environ, **(env or {}), **self.workflow_env}
        merged["PATH"] = f"{self.programs}:{REPOSITORY / 'scripts'}:{merged.get('PATH', '')}"
        merged.pop("GIT_INDEX_FILE", None)
        merged.pop("SPECKIT_GIT_RUN", None)
        merged.pop("SPECKIT_GIT_STEP", None)
        merged.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
        return merged

    def flow(self, *args, env=None):
        merged = self.environment(env)
        observe_route(self.workspace, args)
        divided = self.workspace / ".specify/workflows/runs" / args[1] / "decomposition.json" if len(args) > 1 else None
        if args[0] == "advance" and args[-1] == "accepted" and divided.is_file():
            filed = clerk_fixture.design(self.register, self.workspace, args[1], merged)
            self.assertEqual(filed.returncode, 0, filed.stderr)
        result = subprocess.run(
            ["speckit-flow", *args],
            cwd=self.workspace,
            env=merged,
            capture_output=True,
            text=True,
            timeout=30,
        )
        return result, json.loads(result.stdout) if result.stdout.strip() else None

    def git(self, *args, env=None):
        if env is None:
            env = {**os.environ}
            env.pop("GIT_INDEX_FILE", None)
            env.pop("SPECKIT_GIT_RUN", None)
            env.pop("SPECKIT_GIT_STEP", None)
            env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
        return subprocess.run(
            ["git", *args],
            cwd=self.workspace,
            env=env,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()

    def enrolled_feature(self):
        hosted = self.workspace.parent / (self.workspace.name + "-hosted.git")
        subprocess.run(
            ["git", "init", "-q", "--bare", "-b", "main", str(hosted)], check=True
        )
        self.addCleanup(shutil.rmtree, hosted)
        transport = self.workspace / ".git/hosted-transport"
        transport.write_text(
            '#!/bin/sh\ncase "$*" in\n'
            f"*git-receive-pack*) exec git-receive-pack '{hosted}';;\n"
            f"*) exec git-upload-pack '{hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        env = {
            **os.environ,
            "GIT_SSH_COMMAND": str(transport),
            "GIT_CONFIG_COUNT": "0",
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        env.pop("GIT_INDEX_FILE", None)
        env.pop("SPECKIT_GIT_RUN", None)
        env.pop("SPECKIT_GIT_STEP", None)
        env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
        self.git("symbolic-ref", "HEAD", "refs/heads/main")
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        self.git("config", "core.hooksPath", ".git/hooks")
        (self.workspace / ".git/info/exclude").write_text(".specify/\n")
        hook = self.workspace / ".git/hooks/pre-commit"
        hook.write_text(
            "#!/bin/sh\n! git diff --cached --name-only | grep -qx rejected.txt\n"
        )
        hook.chmod(0o755)
        feature = self.workspace / "specs/001-fixture"
        feature.mkdir(parents=True)
        (feature / "plan.json").write_text(task_document(1, [
            ("T001", "first.txt", [], "Write first.txt", "Read first.txt"),
            ("T002", "second.txt", ["T001"], "Write second.txt", "Read second.txt"),
        ]))
        self.git("add", "specs")
        self.git("commit", "-q", "-m", "Plan the fixture feature", env=env)
        self.git("push", "-q", "origin", "main", env=env)
        return env, hosted, feature

    def test_unit_lands_when_another_writer_publishes_first(self):
        env, hosted, _ = self.enrolled_feature()
        for workflow, preamble, outcome, comparison in (
            ("owner-sdd", ("source",), "executed", "converge"),
            ("writing", ("draft", "skills_read"), "written", "compare"),
            (
                "source-transfer",
                ("transfer", "skills_read", "source_read"),
                "written",
                "compare-source",
            ),
            (
                "mathematical-monograph",
                ("author", "skills_read"),
                "written",
                "check-monograph",
            ),
        ):
            with self.subTest(workflow=workflow):
                identity = f"publish a completed {workflow} unit"
                self.commission(identity, workflow, env=env)
                result, state = self.flow(
                    "start", "--workflow", workflow, identity, env=env
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                run_id = state["run_id"]
                for verdict in preamble:
                    result, state = self.flow(
                        "advance", run_id, state["occurrence_id"], verdict, env=env
                    )
                    self.assertEqual(result.returncode, 0, result.stderr)
                reference = f"references-{workflow}.md"
                with tempfile.TemporaryDirectory() as peer:
                    self.git("clone", "-q", str(hosted), peer)
                    self.git("-C", peer, "config", "core.hooksPath", ".git/hooks")
                    (Path(peer) / reference).write_text("Revised references\n")
                    self.git("-C", peer, "add", reference)
                    self.git("-C", peer, "commit", "-qm", "Correct references", env=env)
                    self.git("-C", peer, "push", "-q", "origin", "main", env=env)
                guard = (
                    Path(__file__).resolve().parents[2]
                    / "spec-kit/workflows/formal/.lake/build/bin/flow"
                )
                hook = self.workspace / ".git/hooks/pre-push"
                hook.write_text(
                    f'#!/bin/sh\ncat > .git/push-refs\nexec "{guard}" stage guard-push "$2" .git/push-refs\n'
                )
                hook.chmod(0o755)
                article = f"article-{workflow}.md"
                (self.workspace / article).write_text("Completed article\n")
                self.git("add", article)
                run = self.workspace / ".specify/workflows/runs" / run_id
                write_commit(run, "Complete the article", [article])
                result, state = self.flow(
                    "advance", run_id, state["occurrence_id"], outcome, env=env
                )
                if result.returncode:
                    failure = json.loads((run / "state.json").read_text())
                    self.fail(
                        str(failure["step_results"].get(failure["current_step_id"]))
                        + result.stderr
                    )
                self.assertIn(comparison, state["gate"]["step_id"].split(":"))
                self.assertEqual(
                    self.git("--git-dir", str(hosted), "show", f"main:{article}"),
                    "Completed article",
                )
                self.assertEqual(
                    self.git("--git-dir", str(hosted), "show", f"main:{reference}"),
                    "Revised references",
                )

    def test_workflow_commits_and_pushes_each_task_unit_in_order(self):
        env, hosted, _ = self.enrolled_feature()
        self.commission("fixture task units", "owner-sdd", env=env)
        result, state = self.flow("start", "fixture task units", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "source", env=env
        )
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

        (self.workspace / "rejected.txt").write_text("fails the commit check\n")
        self.git("add", "rejected.txt")
        write_commit(run, "T001 Write first.txt", ["rejected.txt"])
        planned = self.git("rev-parse", "HEAD")
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done", env=env
        )
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertEqual(state["current_step_id"], "git-commit-execute")
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)

        self.git("mv", "rejected.txt", "first.txt")
        write_commit(run, "T001 Write first.txt", ["first.txt"])
        result, state = self.flow("resume", run_id, env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        first = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(
            self.git("show", "--format=", "--name-only", first), "first.txt"
        )
        self.assertEqual(self.git("--git-dir", str(hosted), "rev-parse", "main"), first)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

        (self.workspace / "second.txt").write_text("second\n")
        self.git("add", "second.txt")
        write_commit(run, "T002 Write second.txt", ["second.txt"])
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "executed", env=env
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(
            self.git("log", "--format=%s", f"{planned}..HEAD").splitlines(),
            ["T002 Write second.txt", "T001 Write first.txt"],
        )
        self.assertEqual(
            self.git("--git-dir", str(hosted), "rev-parse", "main"),
            self.git("rev-parse", "HEAD"),
        )

    def test_landed_task_unit_waits_for_the_next_unit(self):
        env, hosted, _ = self.enrolled_feature()
        self.commission("fixture landed unit", "owner-sdd", env=env)
        result, state = self.flow("start", "fixture landed unit", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "source", env=env
        )
        first_gate = state["occurrence_id"]
        planned = self.git("rev-parse", "HEAD")

        (self.workspace / "first.txt").write_text("first\n")
        self.git("add", "first.txt")
        write_commit(run, "T001 Write first.txt", ["first.txt"])
        result, state = self.flow("advance", run_id, first_gate, "task_done", env=env)
        self.assertEqual((result.returncode, state["status"]), (0, "paused"), state)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        self.assertNotEqual(state["occurrence_id"], first_gate)
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(
            self.git("--git-dir", str(hosted), "rev-parse", "main"),
            self.git("rev-parse", "HEAD"),
        )

    def test_too_large_work_unit_without_a_task_list_gets_a_new_task_list(self):
        env, hosted, _ = self.enrolled_feature()
        self.commission("fixture too large unit", "owner-sdd", env=env)
        result, state = self.flow("start", "fixture too large unit", env=env)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "source", env=env
        )
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        executing = state["occurrence_id"]
        result, _ = self.flow("advance", run_id, executing, "task_too_large", env=env)
        self.assertIn("too-large-unit.json", result.stderr)
        (run / "too-large-unit.json").write_text(json.dumps({
            "tasks": [], "reason": "Two approaches failed.",
            "evidence": [{"kind": "run", "locator": executing}],
        }))
        result, state = self.flow(
            "advance", run_id, executing, "task_too_large", env=env
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("await-decomposition", state["gate"]["step_id"].split(":"), state)
        waiting = state["occurrence_id"]
        planned = self.git("rev-parse", "HEAD")
        result, _ = self.flow("advance", run_id, waiting, "decomposed", env=env)
        self.assertNotEqual(result.returncode, 0)
        start = ("start", "--workflow", "decompose", "--parent", run_id)
        result, _ = self.flow(
            *start, "--feature", "specs/001-fixture", "decompose", env=env
        )
        self.assertIn("specs/001-fixture/plan.json exists", result.stderr)
        result, _ = self.flow(
            *start, "--feature", "specs/002-split", "--tasks", "T002", "decompose",
            env=env,
        )
        self.assertIn("without --tasks", result.stderr)
        result, planning = self.flow(
            *start, "--feature", "specs/002-split", "decompose", env=env
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        decomposition = planning["run_id"]
        result, _ = self.flow(
            "advance", run_id, waiting, "decomposed", "--decomposition", decomposition,
            env=env,
        )
        self.assertNotEqual(result.returncode, 0)

        directory = self.workspace / ".specify/workflows/runs" / decomposition
        proposed = json.loads(task_document(2, [
            ("T001", "first.txt", [], "Write first.txt", "Read first.txt"),
            ("T002", "second.txt", ["T001"], "Write second.txt", "Read the corrected source"),
        ], feature="002-split"))
        (directory / "decomposition.json").write_text(json.dumps({
            "outcome": "decomposed", "tasks": ["T001", "T002"],
            "plans": {"specs/002-split/plan.json": proposed},
            "original_acceptance": "Read the corrected source", "evidence": executing,
        }))
        for verdict in ("decomposed", "accepted"):
            result, planning = self.flow(
                "advance", decomposition, planning["occurrence_id"], verdict, env=env
            )
        self.assertIn("write-tasks", planning["gate"]["step_id"].split(":"), planning)
        split = self.workspace / "specs/002-split"
        split.mkdir()
        (split / "plan.json").write_text(json.dumps(proposed))
        self.git("add", "specs")
        write_commit(directory, "Divide the source correction into T001 and T002", ["specs/002-split/plan.json"])
        result, planning = self.flow(
            "advance", decomposition, planning["occurrence_id"], "written", env=env
        )
        self.assertEqual(
            (result.returncode, planning["status"]), (0, "completed"), planning
        )
        created = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("rev-parse", "HEAD^"), planned)
        self.assertEqual(
            self.git("show", "--format=", "--name-only", created),
            "specs/002-split/plan.json",
        )
        self.assertEqual(
            self.git("--git-dir", str(hosted), "rev-parse", "main"), created
        )

        result, state = self.flow(
            "advance", run_id, waiting, "decomposed", "--decomposition", decomposition,
            env=env,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        inputs = json.loads((run / "state.json").read_text())["inputs"]
        self.assertEqual(
            (inputs["feature_directory"], inputs["task_ids"]),
            ("specs/002-split", "T001,T002"),
        )
        result, _ = self.flow("bind", run_id, env=env)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        bound = json.loads((run / "binding.json").read_text())
        self.assertEqual(
            (bound["feature"], bound["tasks"]), ("specs/002-split", ["T001"])
        )

    def test_reviewed_planning_flaw_ends_the_implementing_run_for_a_revise_successor(
        self,
    ):
        identity = "fixture unreachable acceptance"
        self.commission(identity, "owner-sdd")
        result, state = self.flow("start", identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        (run / "too-large-unit.json").write_text(json.dumps({
            "tasks": [], "reason": "The acceptance contradicts itself.",
            "evidence": [{"kind": "run", "locator": run_id}],
        }))
        for verdict in ("source", "task_too_large"):
            result, state = self.flow(
                "advance", run_id, state["occurrence_id"], verdict
            )
        self.assertIn("await-decomposition", state["gate"]["step_id"].split(":"), state)
        result, planning = self.flow(
            "start",
            "--workflow",
            "decompose",
            "--parent",
            run_id,
            "--feature",
            "specs/001-fixture",
            "decompose",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.git("remote", "add", "origin", "https://github.com/dzackgarza/fixture")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid",
            "commit", "-q", "--allow-empty", "--no-verify", "-m", "Before")
        report = self.workspace / ".specify/workflows/runs" / planning["run_id"] / "decomposition.json"
        report.write_text(json.dumps({
            "outcome": "planning_flaw", "tasks": [], "plans": {},
            "original_acceptance": "Both write and forbid the file.", "evidence": run_id,
        }))
        for verdict in ("planning_flaw", "accepted"):
            result, planning = self.flow(
                "advance", planning["run_id"], planning["occurrence_id"], verdict
            )
        self.assertEqual(
            (result.returncode, planning["status"]), (0, "completed"), planning
        )
        self.assertFalse((self.workspace / "specs/001-fixture/plan.json").exists())
        result, _ = self.flow(
            "advance",
            run_id,
            state["occurrence_id"],
            "decomposed",
            "--decomposition",
            planning["run_id"],
        )
        self.assertNotEqual(result.returncode, 0)
        result, state = self.flow(
            "advance",
            run_id,
            state["occurrence_id"],
            "planning_flaw",
            "--decomposition",
            planning["run_id"],
        )
        self.assertEqual((result.returncode, state["status"]), (1, "failed"), state)
        self.assertEqual(state["current_step_id"], "task-planning-flaw-failure")
        result, successor = self.flow("start", "--supersede", run_id, identity)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(successor["supersedes"], run_id)
        self.assertIn("intake", successor["gate"]["step_id"].split(":"), successor)

    def test_hourly_reselects_after_invalid_assignment_without_completing(self):
        home = self.workspace / "home"
        home.mkdir()
        (home / "ai").symlink_to(REPOSITORY)

        def invoke(*args):
            return self.flow(*args, env={"HOME": str(home)})

        result, state = invoke(
            "start",
            "--workflow",
            "hourly-github-implementation",
            "fixture hourly delivery",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        directory = self.workspace / ".specify/workflows/runs" / state["run_id"]
        (directory / "request.md").write_text(
            "Test-only assignment: complete one issue.\n"
        )

        def advance(stage, outcome):
            nonlocal state
            self.assertIn(stage, state["gate"]["step_id"].split(":"), state)
            (directory / "work.md").write_text(
                f"Occurrence: {state['occurrence_id']}\nOutcome: {outcome}\n"
                "Test-only transition: no assignment or publication supplied.\n"
            )
            result, state = invoke(
                "advance", state["run_id"], state["occurrence_id"], outcome
            )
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
        self.commission("fixture/project#827", "owner-sdd")
        runner = str(REPOSITORY / "scripts/speckit-flow")
        completed = subprocess.run(
            [runner, "start", "fixture/project#827"],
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
            [runner, "next", str(state["run_id"])],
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
                runner,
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
