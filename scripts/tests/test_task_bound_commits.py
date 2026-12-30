import json
import os
import re
import shlex
import shutil
import subprocess
import time
import unittest
from pathlib import Path

import yaml
from github_api import GITHUB, GitHubGraphQL
from task_fixture import (
    HELPER,
    NEXT_UNIT_REFUSAL,
    REPOSITORY,
    TASKS,
    TO_EXECUTE,
    TaskFixture,
    fixture_commission,
    task_document,
    with_milestone,
)


class TaskBoundCommitTest(TaskFixture):
    def github_fixture(self, name):
        """Serve github/fixtures/NAME.json as the GitHub GraphQL API for this test's gh calls."""
        server = self.enterContext(GitHubGraphQL(GITHUB / "fixtures" / f"{name}.json"))
        self.env.pop("GH_TOKEN", None)
        self.env.update(server.env)
        return server

    def tick(self, task):
        path = self.workspace / "specs/001-fixture/tasks.md"
        path.write_text(path.read_text().replace(f"- [ ] {task}", f"- [x] {task}"))
        self.git("add", "specs/001-fixture/tasks.md")

    def test_completed_investigation_admits_only_its_commissioned_run(self):
        feature = "specs/001-fixture"
        issue = "dzackgarza/fixture#1"
        frozen_dir = self.workspace / "commission-lifecycle"
        frozen_dir.mkdir()
        (frozen_dir / "git-stage.py").symlink_to(HELPER)
        (frozen_dir / "formal").symlink_to(HELPER.parent / "formal")

        def guard(step):
            return {
                "id": step,
                "type": "shell",
                "strict": True,
                "timeout": 60,
                "output_format": "json",
                "env": {
                    "SPECKIT_GIT_RUN": "{{ context.run_id }}",
                    "SPECKIT_GIT_STEP": step,
                },
                "run": 'python3 "$SPECKIT_WORKFLOW_DIR/git-stage.py" guard-commission',
            }

        definition = {
            "schema_version": "1.0",
            "workflow": {
                "id": "owner-sdd",
                "name": "Commission completion lifecycle fixture",
                "version": "1.0.0",
            },
            "inputs": {
                "work_unit": {"type": "string", "required": True},
                "execute_result": {"type": "string", "default": ""},
                "converge_result": {"type": "string", "default": ""},
            },
            "steps": [
                guard("guard-commission-execute"),
                {
                    "id": "execute",
                    "type": "gate",
                    "verdict_input": "execute_result",
                    "message": "Advance the commissioned execution",
                    "options": ["executed", "reject"],
                    "on_reject": "retry",
                },
                guard("guard-commission-converge"),
                {
                    "id": "converge",
                    "type": "gate",
                    "verdict_input": "converge_result",
                    "message": "Converge the commissioned execution",
                    "options": ["converged", "reject"],
                    "on_reject": "retry",
                },
            ],
        }
        frozen = frozen_dir / "owner-sdd.yml"
        frozen.write_text(yaml.safe_dump(definition, sort_keys=False))
        self.commission_for_feature(feature)
        started = subprocess.run(
            [
                "specify",
                "workflow",
                "run",
                str(frozen),
                "--json",
                "--input",
                f"work_unit={feature}",
            ],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        run_id = json.loads(started.stdout)["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow("next", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("advance", run_id, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        native_state = json.loads((run / "state.json").read_text())
        converge_guard = native_state["step_results"]["guard-commission-converge"]
        self.assertEqual(converge_guard["status"], "completed", converge_guard)

        investigation_id = self._investigation_ids[issue]
        investigation = self.workspace / ".specify/workflows/runs" / investigation_id
        sealed = json.loads((investigation / "commission.json").read_text())
        self.assertEqual(
            converge_guard["output"]["data"]["commission_sha256"],
            sealed["sha256"],
            converge_guard,
        )
        investigation_state_path = investigation / "state.json"
        investigation_state = json.loads(investigation_state_path.read_text())
        investigation_state["status"] = "completed"
        investigation_state["inputs"]["verify_result"] = "verified"
        investigation_state_path.write_text(json.dumps(investigation_state) + "\n")

        delivered = subprocess.run(
            ["python3", str(HELPER), "guard-commission"],
            cwd=self.workspace,
            env={
                **self.env,
                "SPECKIT_GIT_RUN": run_id,
                "SPECKIT_GIT_STEP": "guard-commission-deliver",
            },
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(delivered.returncode, 0, delivered.stdout + delivered.stderr)
        self.assertEqual(
            json.loads(delivered.stdout),
            {
                "commission_sha256": sealed["sha256"],
                "workflow": "owner-sdd",
            },
        )

        unrelated, _ = self.flow("start", issue)
        self.assertNotEqual(unrelated.returncode, 0, unrelated.stdout)
        started, fresh_investigation = self.flow(
            "start", "--workflow", "systemic-investigation", issue
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        self.assertEqual(fresh_investigation["workflow_id"], "systemic-investigation")
        self.assertNotEqual(fresh_investigation["run_id"], investigation_id)
        self.assertEqual(fresh_investigation["work_unit"], issue)

    def test_uncommissioned_frozen_execute_guards_are_atomic(self):
        def strip_guards(steps):
            kept = []
            for step in steps:
                if str(step.get("id", "")).startswith("guard-commission"):
                    continue
                for key in ("steps", "then", "else"):
                    if isinstance(step.get(key), list):
                        step[key] = strip_guards(step[key])
                kept.append(step)
            return kept

        definition = yaml.safe_load(
            (REPOSITORY / "spec-kit/workflows/owner-sdd.yml").read_text()
        )
        definition["steps"] = strip_guards(definition["steps"])
        frozen_dir = self.workspace / "frozen-workflow"
        frozen_dir.mkdir()
        (frozen_dir / "git-stage.py").symlink_to(HELPER)
        (frozen_dir / "formal").symlink_to(self.definitions / "formal")
        frozen = frozen_dir / "owner-sdd.yml"
        frozen.write_text(yaml.safe_dump(definition))
        issue = "dzackgarza/fixture#1"
        runs = self.workspace / ".specify/workflows/runs"

        def run_count():
            return len(list(runs.glob("*/state.json"))) if runs.is_dir() else 0

        before = run_count()
        result, _ = self.flow("start", "--workflow", "owner-sdd", issue)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(
            f"speckit-flow start --workflow systemic-investigation {issue}",
            result.stderr,
        )
        self.assertEqual(run_count(), before)
        result, investigation = self.flow(
            "start", "--workflow", "systemic-investigation", issue
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        investigation_id = investigation["run_id"]
        before = run_count()
        result, _ = self.flow("start", "--workflow", "owner-sdd", issue)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(f"speckit-flow next {investigation_id}", result.stderr)
        self.assertEqual(run_count(), before)

        def frozen_run(**extra):
            inputs = {
                "work_unit": "specs/001-fixture",
                "intake_result": "analyze",
                "authorization_result": "implement",
                "product_ideation_result": "framed",
                "interaction_design_result": "proposed",
                "product_design_review_result": "accepted",
                "revise_spec_result": "retained",
                "specification_review_result": "aligned",
                "analyze_result": "consistent",
                **extra,
            }
            started = subprocess.run(
                [
                    "specify",
                    "workflow",
                    "run",
                    str(frozen),
                    "--json",
                    *[
                        arg
                        for k, v in inputs.items()
                        for arg in ("--input", f"{k}={v}")
                    ],
                ],
                cwd=self.workspace,
                env=self.env,
                capture_output=True,
                text=True,
                timeout=30,
            )
            if started.returncode:
                failed_id = json.loads(started.stdout)["run_id"]
                failed_state = json.loads((runs / failed_id / "state.json").read_text())
                detail = failed_state["step_results"].get(
                    failed_state["current_step_id"]
                )
                self.fail(started.stdout + started.stderr + json.dumps(detail))
            return json.loads(started.stdout)["run_id"]

        self.specify("specs/001-fixture")
        run_id = frozen_run()
        run = runs / run_id
        (run / "holder").write_text("old-holder\n")
        (run / "handed").write_text("3\n")
        (run / "binding.json").write_text(
            json.dumps(
                {
                    "unit": "1",
                    "tasks": ["T001"],
                    "paths": ["first/**"],
                    "feature": "specs/001-fixture",
                    "base_sha": self.git("rev-parse", "HEAD"),
                }
            )
            + "\n"
        )

        def snapshot(directory):
            return {
                name: (directory / name).read_bytes()
                for name in (
                    "holder",
                    "handed",
                    "binding.json",
                    "state.json",
                    "workflow.yml",
                )
                if (directory / name).is_file()
            } | {
                "HEAD": self.git("rev-parse", "HEAD").encode(),
                "staged": self.git("diff", "--cached", "--name-only").encode(),
                "status": self.git("status", "--porcelain").encode(),
            }

        before_bytes = snapshot(run)
        result, state = self.flow("next", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(snapshot(run), before_bytes)
        occurrence = state["occurrence_id"]
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

        def attempt(*args):
            before_bytes = snapshot(run)
            result, _ = self.flow(*args)
            self.assertNotEqual(result.returncode, 0, (args, result.stdout))
            self.assertIn(f"speckit-flow next {investigation_id}", result.stderr)
            self.assertNotIn("assignment", result.stdout)
            self.assertEqual(snapshot(run), before_bytes, args)
            return result

        attempt("next", run_id, "--holder", "ses_newholder0000001")
        attempt("resume", run_id)
        attempt("bind", run_id)
        attempt(
            "advance",
            run_id,
            occurrence,
            "task_done",
            "--path",
            "first/a.txt",
            "--message",
            "T001 Write first/a.txt",
        )
        original_state = (run / "state.json").read_bytes()
        waiting = json.loads(original_state)
        waiting["status"] = "running"
        waiting["current_step_id"] = "prepare-focused"
        (run / "state.json").write_text(json.dumps(waiting))
        before_bytes = snapshot(run)
        prepared = subprocess.run(
            ["python3", str(HELPER), "prepare-focused"],
            cwd=self.workspace,
            env={**self.env, "SPECKIT_PREPARE_RUN": run_id},
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertNotEqual(prepared.returncode, 0, prepared.stdout)
        self.assertIn(f"speckit-flow next {investigation_id}", prepared.stderr)
        self.assertEqual(snapshot(run), before_bytes)
        (run / "state.json").write_bytes(original_state)
        investigation_id, _ = self.commission(
            issue,
            feature="specs/001-fixture",
            tasks=("T001",),
            route={"kind": "next", "run": run_id},
        )
        (self.workspace / "first").mkdir(exist_ok=True)
        (self.workspace / "first/a.txt").write_text("first\n")
        tasks_path = self.workspace / "specs/001-fixture/tasks.md"
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "first/a.txt", "specs/001-fixture/tasks.md")
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text("first/a.txt\n")
        result, state = self.flow("advance", run_id, occurrence, "executed")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        (runs / investigation_id / "invalidation.json").write_text("{}\n")
        before_bytes = snapshot(run)
        result, _ = self.flow("advance", run_id, state["occurrence_id"], "converged")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(f"speckit-flow next {investigation_id}", result.stderr)
        self.assertEqual(snapshot(run), before_bytes)
        (run / "handed").write_text("3\n")
        self.commission(
            issue,
            feature="specs/001-fixture",
            tasks=("T001",),
            route={"kind": "next", "run": run_id},
        )
        result, state = self.flow("next", run_id, "--holder", "ses_newholder0000001")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual((run / "holder").read_text(), "ses_newholder0000001\n")
        self.assertEqual((run / "handed").read_text(), "4\n")
        contract = json.loads((run / "operation-contract.json").read_text())
        self.assertEqual(state["operation_contract"]["sha256"], contract["sha256"])
        self.assertIn(contract["sha256"], state["assignment"])

    def test_feature_task_run_is_commissioned_beside_the_investigation_of_its_issue(
        self,
    ):
        def strip_guards(steps):
            kept = []
            for step in steps:
                if str(step.get("id", "")).startswith("guard-commission"):
                    continue
                for key in ("steps", "then", "else"):
                    if isinstance(step.get(key), list):
                        step[key] = strip_guards(step[key])
                kept.append(step)
            return kept

        definition = yaml.safe_load(
            (REPOSITORY / "spec-kit/workflows/writing.yml").read_text()
        )
        definition["steps"] = strip_guards(definition["steps"])
        frozen_dir = self.workspace / "frozen-workflow"
        frozen_dir.mkdir()
        (frozen_dir / "git-stage.py").symlink_to(HELPER)
        (frozen_dir / "formal").symlink_to(HELPER.parent / "formal")
        frozen = frozen_dir / "writing.yml"
        frozen.write_text(yaml.safe_dump(definition))
        issue = "dzackgarza/fixture#1"
        feature = "specs/001-fixture"
        unit = f"{feature}:T002:first/card.md"
        path = self.workspace / feature / "tasks.md"
        plan = self.workspace / feature / "plan.md"
        card = self.workspace / "first/card.md"
        card.parent.mkdir()
        card.write_text("# Card\n")
        plan.write_text("Use the `writing` workflow with public source extensions .md\n")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(card), str(plan))
        self.git("commit", "-qm", "Add the card")
        path.write_text(
            "# Work unit [#1](https://github.com/dzackgarza/fixture/issues/1)\n\n"
            f"BASE: `{self.git('rev-parse', 'HEAD')}`\n\n"
            "- [x] T001 Write first/a.txt\n"
            "- [ ] T002 Correct all 1 public source artifacts under `first` "
            "from `first/card.md` through `first/card.md` inclusive at BASE\n"
        )
        self.git("add", str(path))
        self.git("commit", "-qm", "Land the first unit")
        self.env.pop("SPECKIT_TRIVIAL")
        issue_investigation, _ = self.commission(
            issue,
            workflow="source-transfer",
            feature=feature,
            tasks=("T001",),
            route={"kind": "next", "run": "ac05f7f9"},
        )
        started = subprocess.run(
            [
                "specify",
                "workflow",
                "run",
                str(frozen),
                "--json",
                "--input",
                f"work_unit={unit}",
                "--input",
                "intake_result=draft",
                "--input",
                "read_skills_result=skills_read",
            ],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        run_id = json.loads(started.stdout)["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow("next", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(state["gate"]["step_id"].split("/")[-1], "write", state)

        refused, _ = self.flow("next", run_id, "--holder", "ses_newholder0000001")
        self.assertNotEqual(refused.returncode, 0, refused.stdout)
        self.assertFalse((run / "holder").exists())
        route = re.search(r"Continue with (speckit-flow .+)\.$", refused.stderr.strip())
        self.assertIsNotNone(route, refused.stderr)
        named = subprocess.run(
            shlex.split(route[1]),
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=120,
        )
        self.assertEqual(named.returncode, 0, named.stdout + named.stderr)
        investigation = json.loads(named.stdout)
        self.assertEqual(investigation["workflow_id"], "systemic-investigation")
        self.assertNotEqual(investigation["run_id"], issue_investigation, route[1])
        self.assertEqual(investigation["work_unit"], unit)

        commissioned, _ = self.commission(
            issue,
            workflow="writing",
            feature=feature,
            tasks=("T002",),
            route={"kind": "next", "run": run_id},
            investigation_identity=unit,
        )
        self.assertEqual(commissioned, investigation["run_id"])
        result, handed = self.flow("next", run_id, "--holder", "ses_newholder0000001")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual((run / "holder").read_text(), "ses_newholder0000001\n")
        result, advanced = self.flow(
            "advance", run_id, handed["occurrence_id"], "written"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(
            advanced["gate"]["step_id"].split("/")[-1], "compare", advanced
        )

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
                ["just", "test-focused"],
                cwd=self.workspace,
                env=self.env,
                capture_output=True,
                text=True,
                timeout=65,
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
            self.assertEqual(
                self.git("--git-dir", str(self.hosted), "rev-parse", "main"), planned
            )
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

        source.write_text(
            original.replace("focused assertion ran", "updated focused assertion ran")
        )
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
        self.assertEqual(
            [entry["exit_code"] == 0 for entry in attempts], [True, True, False, True]
        )
        for entry in attempts:
            self.assertEqual(entry["command"], ["just", "_prepare-focused"])
            self.assertGreaterEqual(entry["elapsed_seconds"], 0)
        self.assertIn("up to date", attempts[1]["stdout"] + attempts[1]["stderr"])
        self.assertIn("error:", attempts[2]["stderr"])

    def test_bind_respects_cross_feature_prerequisites(self):
        self.commission_for_feature("specs/009-service")
        result, state = self.flow("start", "specs/009-service")
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        result, _ = self.flow("advance", run, state["occurrence_id"], "analyze")
        self.assertEqual(result.returncode, 0, result.stderr)
        result, binding = self.flow("bind", run)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("010-recording/tasks.md:T003", result.stderr)
        self.assertFalse((self.workspace / ".specify/workflows/runs" / run / "binding.json").exists())

    def test_assignment_and_recovery_cannot_bypass_the_waiting_head(self):
        repository = "dzackgarza/fixture"
        self.github_fixture("assignment-waiting-feature")
        feature = "specs/003-preparation"

        def native(run, *inputs):
            argv = [
                "specify",
                "workflow",
                "resume" if inputs else "status",
                run.name,
                "--json",
                *inputs,
            ]
            result = subprocess.run(
                argv,
                cwd=self.workspace,
                env=self.env,
                capture_output=True,
                text=True,
                timeout=30,
            )
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            return json.loads(result.stdout)

        def occurrence(state):
            gate = state["gate"]
            return "/".join(
                [*(str(part) for part in gate.get("scope_path", [])), gate["step_id"]]
            )

        blocked = self.native_run(feature)
        result, bound = self.flow("bind", blocked.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bound["tasks"], ["T001"])
        state = native(blocked)
        result, _ = self.flow(
            "block", blocked.name, occurrence(state), "Compiler fixture unavailable"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        original = (blocked / "binding.json").read_bytes()
        source = self.workspace / "source.c"
        source.write_text(source.read_text() + "\n")
        self.git("add", str(source))
        original_source = self.git("show", ":source.c")
        result, assignment = self.flow("assign", repository)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIsNone(assignment["command"], assignment)
        self.assertIn(f"{repository}#3", assignment["skipped"])
        self.assertEqual((blocked / "binding.json").read_bytes(), original)
        self.assertEqual(self.git("show", ":source.c"), original_source)
        self.assertTrue(source.read_text().endswith("\n\n"))
        self.commission_for_feature(feature, tasks=("T002",))
        refused, _ = self.flow("start", "--feature", feature, "--tasks", "T002", f"{feature}:T002")
        self.assertNotEqual(refused.returncode, 0)
        self.assertEqual((blocked / "binding.json").read_bytes(), original)
        state = native(blocked)
        result, _ = self.flow(
            "unblock", blocked.name, occurrence(state), "Compiler fixture restored"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        _, resumed = self.flow("assign", repository)
        self.assertEqual(
            (resumed["run_id"], resumed["tasks"]), (blocked.name, ["T001"])
        )

    def test_only_a_landed_provider_releases_cutover(self):
        service = "specs/009-service"
        recorder = "specs/010-recording"
        run = self.native_run(service)
        self.assertIn(
            "010-recording/tasks.md:T003", (run / "dependencies.dot").read_text()
        )
        result, unit = self.flow("bind", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("010-recording/tasks.md:T003", result.stderr)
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
        self.commission_for_feature(service, tasks=("T003",))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T003"], result.stderr)

    def test_invalid_prerequisite_stops_task_publication(self):
        run = self.native_run(
            "specs/009-service",
            intake_result="tasks",
            plan_result="retained",
            speckit_review_plan_verdict="approve",
            checklist_result="checked",
        )
        path = self.workspace / "specs/009-service/tasks.md"
        path.write_text(path.read_text().replace("fixture#12:T003", "fixture#99:T003"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Plan cutover\n")
        before = self.git("rev-parse", "HEAD")
        result, state = self.flow("next", run.name)
        self.assertEqual(state["gate"]["step_id"].split(":")[-1], "tasks", state)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "tasked")
        self.assertEqual(result.returncode, 1, state)
        error = json.loads((run / "state.json").read_text())["step_results"][
            "git-commit-tasks"
        ]["output"]["stderr"]
        self.assertIn("fixture#99:T003", error)
        self.assertEqual(self.git("rev-parse", "HEAD"), before)

    def provider(self, mark, transport="path"):
        """Serve dzackgarza/provider from a local bare repository whose list has T001 of issue 3."""
        root = self.workspace.parent
        bare = root / "provider.git"
        source = root / "provider"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(bare)], check=True)
        subprocess.run(["git", "init", "-q", "-b", "main", str(source)], check=True)
        (source / "specs/001-provider").mkdir(parents=True)
        (source / "specs/001-provider/tasks.md").write_text(
            task_document(
                3, [("T001", mark, "provided/**", [], "Provide", "It is provided")]
            ).replace("dzackgarza/fixture/issues/3", "dzackgarza/provider/issues/3")
        )
        for command in (["add", "specs"], ["commit", "-qm", "Plan the provider"], ["push", "-q", str(bare), "main"]):
            subprocess.run(["git", "-c", "core.hooksPath=/dev/null", *command], cwd=source, env=self.env, check=True)
        address = f"file://{bare}" if transport == "file" else str(bare)
        settings = [(f"url.{address}.insteadOf", "https://github.com/dzackgarza/provider.git")]
        if transport == "file":
            subprocess.run(["git", "config", "uploadpack.allowFilter", "true"], cwd=bare, check=True)
            settings.append(("protocol.file.allow", "always"))
        self.env["GIT_CONFIG_COUNT"] = str(len(settings))
        for index, (key, value) in enumerate(settings):
            self.env[f"GIT_CONFIG_KEY_{index}"] = key
            self.env[f"GIT_CONFIG_VALUE_{index}"] = value
        self.env["SPECKIT_MIRRORS"] = str(root / "mirrors")
        return source, bare

    def publish_provider(self, source, bare):
        path = source / "specs/001-provider/tasks.md"
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        for command in (["commit", "-qam", "Land T001"], ["push", "-q", str(bare), "main"]):
            subprocess.run(["git", "-c", "core.hooksPath=/dev/null", *command], cwd=source, env=self.env, check=True)

    def consumer(self, units):
        feature = "specs/011-consumer"
        (self.workspace / feature).mkdir()
        (self.workspace / feature / "tasks.md").write_text(task_document(20, units))
        self.git("add", feature)
        subprocess.run(
            ["git", "commit", "-qm", "Plan the consumer"],
            check=True,
            cwd=self.workspace,
            env={**self.env, "SPECKIT_TRIVIAL": "1"},
        )
        return feature

    def test_foreign_prerequisite_waits_until_published(self):
        source, bare = self.provider(" ")
        feature = self.consumer(
            [("T001", " ", "consumer/**", ["dzackgarza/provider#3:T001"], "Consume", "It is consumed")]
        )
        run = self.native_run(feature, task_ids="T001")
        result, _ = self.flow("bind", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("dzackgarza/provider#3:T001", result.stderr)
        self.assertNotIn("local providers", result.stderr)
        self.publish_provider(source, bare)
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001"], result.stderr)
        before = self.git("rev-parse", "HEAD")
        self.land(run, feature, "T001", "executed")
        self.assertNotEqual(self.git("rev-parse", "HEAD"), before)
        self.assertIn("- [x] T001", self.git("show", f"HEAD:{feature}/tasks.md"))

    def test_foreign_prerequisite_of_a_later_unit_does_not_stop_the_first(self):
        self.provider(" ")
        feature = self.consumer(
            [
                ("T001", " ", "first/**", [], "Start", "It starts"),
                ("T002", " ", "second/**", ["T001", "dzackgarza/provider#3:T001"], "Consume", "It is consumed"),
            ]
        )
        run = self.native_run(feature, task_ids="T001")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001"], result.stderr)

    def test_unknown_foreign_prerequisite_waits_and_is_named(self):
        self.provider(" ")
        feature = self.consumer(
            [("T001", " ", "consumer/**", ["dzackgarza/provider#3:T009"], "Consume", "It is consumed")]
        )
        run = self.native_run(feature, task_ids="T001")
        result, _ = self.flow("bind", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(
            "dzackgarza/provider#3:T009 (no task list on main there has it)", result.stderr
        )

    def test_foreign_prerequisite_without_network(self):
        source, bare = self.provider(" ", transport="file")
        feature = self.consumer(
            [("T001", " ", "consumer/**", ["dzackgarza/provider#3:T001"], "Consume", "It is consumed")]
        )
        run = self.native_run(feature, task_ids="T001")
        result, _ = self.flow("bind", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("dzackgarza/provider#3:T001", result.stderr)
        mirror = self.workspace.parent / "mirrors/dzackgarza/provider.git"
        read_at = (mirror / "published-at").read_text().strip()
        self.assertTrue(read_at)
        self.assertEqual(
            subprocess.run(["git", "config", "remote.origin.promisor"], cwd=mirror, env=self.env,
                           capture_output=True, text=True).stdout.strip(),
            "true",
        )
        self.publish_provider(source, bare)
        subprocess.run(["git", "fetch", "-q", "origin", "+refs/heads/main:refs/heads/main"],
                       cwd=mirror, env=self.env, check=True)
        bare.rename(bare.with_name("provider-gone.git"))
        result, _ = self.flow("bind", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("dzackgarza/provider#3:T001", result.stderr)
        notice = [line for line in result.stderr.splitlines() if read_at in line]
        self.assertEqual(len(notice), 1, result.stderr)
        self.assertIn("dzackgarza/provider", notice[0])

    def test_commit_rechecks_the_provider(self):
        run = self.native_run("specs/010-recording")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T003"], result.stderr)
        provider = self.workspace / "specs/009-service/tasks.md"
        provider.write_text(provider.read_text().replace("- [x] T001", "- [ ] T001"))
        self.git("add", str(provider))
        subprocess.run(
            ["git", "commit", "-qm", "Reopen service foundation"],
            check=True,
            cwd=self.workspace,
            env={**self.env, "SPECKIT_TRIVIAL": "1"},
        )
        before = self.git("rev-parse", "HEAD")
        path = self.workspace / "specs/010-recording/tasks.md"
        path.write_text(path.read_text().replace("- [ ] T003", "- [x] T003"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Land recording\n")
        (run / "commit-paths.txt").write_text("")
        _, state = self.flow("next", run.name)
        result, state = self.flow(
            "advance", run.name, state["occurrence_id"], "executed"
        )
        self.assertEqual(result.returncode, 1, state)
        self.assertIn("009-service/tasks.md:T001", result.stderr)
        self.assertEqual(json.loads((run / "binding.json").read_text()), unit)
        self.assertEqual(self.git("rev-parse", "HEAD"), before)

    def test_units_for_open_agents_land_out_of_order_in_one_commissioned_run(self):
        feature = "specs/013-open"
        issue = "dzackgarza/fixture#202"
        rows = [
            ("T001", " ", "core/**", [], "Agent: frontier. Write core.txt", "Read core.txt"),
            ("T002", " ", "use/**", ["T001"], "Agent: open-high. Use core.txt", "Read use.txt"),
            ("T003", " ", "one/**", [], "Agent: open-standard. Write one.txt", "Read one.txt"),
            ("T004", " ", "two/**", ["T003"], "Agent: open-high. Write two.txt", "Read two.txt"),
        ]
        path = self.plan_unscoped_feature(feature, rows)
        run, bound, unit = self.issue_run(feature, issue, ("T002", "T003", "T004"))
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.assertEqual(unit["tasks"], ["T003"])
        self.land(run, feature, "T003", "task_done")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T004"])
        self.land(run, feature, "T004", "task_done")
        self.assertIn("Spec-Kit-Tasks: T004", self.git("show", "-s", "--format=%B", "HEAD"))
        self.assertRegex(self.refused_bind(run), NEXT_UNIT_REFUSAL.format(issue=issue))
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.assertEqual(path.read_text().count("- [x]"), 3)

    def test_a_unit_cannot_mix_open_agents_with_ordered_work(self):
        feature = "specs/014-mixed"
        path = self.plan_unscoped_feature(feature, [
            ("T001", " ", "core/**", [], "Agent: frontier. Write core.txt", "Read core.txt"),
            ("T002", " ", "core/**", [], "Agent: open-high. Use core.txt", "Read use.txt"),
        ])
        path.write_text(
            path.read_text().replace("Unit 1: T001", "Unit 1: T001, T002").replace("### Unit 2: T002\nPaths: core/**\n", "")
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-qam", "Put both tasks in one unit")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.commission("dzackgarza/fixture#202", feature=feature, tasks=("T001", "T002"))
        refused, _ = self.flow("start", "--feature", feature, "--tasks", "T001,T002", "dzackgarza/fixture#202")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("open agents", refused.stderr)

    def test_cycles_and_membership_at_analysis(self):
        feature = "specs/001-fixture"
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run(feature)
        path = self.workspace / feature / "tasks.md"
        grouped = (
            task_document(
                1,
                [
                    ("T001", " ", "first/**", [], "Write file", "Read file"),
                    ("T002", " ", "first/**", ["T003"], "Consume data", "Read data"),
                    (
                        "T003",
                        " ",
                        "second.txt",
                        ["T001"],
                        "Produce data",
                        "Data available",
                    ),
                ],
            )
            .replace("Unit 1: T001", "Unit 1: T001, T002")
            .replace("### Unit 2: T002\nPaths: first/**\n", "")
        )

        def validate(candidate):
            path.write_text(candidate)
            return subprocess.run(
                ["python3", str(HELPER), "validate-tasks"],
                cwd=self.workspace,
                env={**self.env, "SPECKIT_GIT_RUN": run.name},
                capture_output=True,
                text=True,
            )

        control = validate(TASKS)
        self.assertEqual(control.returncode, 0, control.stderr)
        self.assertEqual(json.loads(control.stdout)["ready"][0]["tasks"], ["T001"])
        cases = [
            (
                TASKS.replace("prerequisites = []", 'prerequisites = ["T002"]'),
                ["T001", "T002"],
            ),
            (grouped, ["T001", "T002", "T003"]),
            (
                grouped.replace('["T003"]', "[]").replace(
                    "prerequisites = []", 'prerequisites = ["T002"]', 1
                ),
                ["T001", "T002"],
            ),
            (TASKS.replace("- [ ] T002", "- [x] T002"), ["Checked after an unfinished task", "T002"]),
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

    def test_task_list_declares_inspectable_bounded_milestones(self):
        feature = "specs/001-fixture"
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run(feature)
        path = self.workspace / feature / "tasks.md"

        def validate(candidate):
            path.write_text(candidate)
            return subprocess.run(
                ["python3", str(HELPER), "validate-tasks"],
                cwd=self.workspace,
                env={**self.env, "SPECKIT_GIT_RUN": run.name},
                capture_output=True,
                text=True,
            )

        planned = with_milestone(TASKS)
        split = planned.replace(
            "### Unit 2: T002",
            "## Milestone v1.2: Read both\nDeliverable: Both files\n"
            "Inspect: cat second.txt\nAcceptance: just _milestone-two\n### Unit 2: T002",
        )
        rows = [
            (f"T{index:03}", " ", f"file{index}", [], "Write it", "Read it")
            for index in range(1, 14)
        ]
        for candidate in (TASKS, planned, split):
            check = validate(candidate)
            self.assertEqual(check.returncode, 0, check.stderr)
        for candidate, reason in (
            (planned.replace("Inspect: cat first/a.txt\n", ""), "v1.1 does not declare Inspect"),
            (planned.replace("Budget: 2h", "Budget: 9h", 1), "Unit 1 needs a line `Budget"),
            (planned.replace("Budget: 2h\n", "", 1), "Unit 1 needs a line `Budget"),
            (split.replace("Milestone v1.2", "Milestone v1.1"), "Duplicate milestone id: v1.1"),
            (
                TASKS.replace("### Unit 2: T002", split.split("second.txt\n")[0].split("## ")[-1]),
                "",
            ),
            (with_milestone(task_document(1, rows), "4h"), "plans 52h"),
        ):
            with self.subTest(reason=reason):
                check = validate(candidate)
                self.assertEqual(check.returncode, 1, check.stdout)
                self.assertIn(reason, check.stderr)

        self.env["SPECKIT_TRIVIAL"] = "1"
        path.write_text(planned)
        self.git("add", str(path))
        self.git("commit", "-qm", "Declare the milestone")
        self.assertIn("declares no milestone", validate(TASKS).stderr)
        self.git("rm", "-q", "--cached", str(path))
        self.git("commit", "-qm", "Withdraw the task list")
        self.assertIn("declares no milestone", validate(TASKS).stderr)
        self.assertEqual(validate(planned).returncode, 0)

    def test_a_run_whose_unit_another_clone_took_lands_nothing(self):
        feature = "specs/025-taken"
        path = self.plan_unscoped_feature(
            feature, [("T001", " ", "first/**", [], "Write first.txt", "Read first.txt")]
        )
        run = self.native_run(feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001")
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        (mine,) = self.owners()
        self.assertEqual((mine["run"], mine["feature"], mine["tasks"]), (run.name, feature, ["T001"]))
        bare = ("--git-dir", str(self.hosted))
        taken = f"taken\n\n{json.dumps([mine | {'run': '0badc0de'}])}\n"
        commit = self.git(
            *bare, "commit-tree", "-p", "refs/heads/unit-owners", "-m", taken, "refs/heads/unit-owners^{tree}"
        )
        self.git(*bare, "update-ref", "refs/heads/unit-owners", commit)
        before = self.git("rev-parse", "HEAD")
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Land T001\n")
        (run / "commit-paths.txt").write_text("")
        _, state = self.flow("next", run.name)
        _, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(state["current_step_id"], "git-commit-execute", state)
        self.assertIn("no longer owns this work: run 0badc0de", self.step_error(run))
        self.assertEqual(self.git("rev-parse", "HEAD"), before)
        self.assertEqual(self.git(*bare, "rev-parse", "main"), before)

    def test_finished_assignment_preserves_the_unfinished_milestone(self):
        feature = "specs/014-milestone"
        path = self.plan_unscoped_feature(feature, [
            ("T001", " ", "first.txt", [], "Write first.txt", "Read first.txt"),
            ("T002", " ", "use.txt", ["T001"], "Write use.txt", "Read use.txt"),
        ], budget="2h")
        run = self.native_run(feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001")
        bare = ("--git-dir", str(self.hosted), "rev-parse")
        before = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git(*bare, "main"), before)
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        (self.workspace / "first.txt").write_text("first\n")
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", "first.txt", str(path))
        (run / "commit-paths.txt").write_text("first.txt\n")
        (run / "commit-message.txt").write_text("Land T001\n")
        _, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, state)
        head = self.git("rev-parse", "HEAD")
        self.assertNotEqual(head, before)
        self.assertEqual(self.git("rev-parse", "HEAD^"), before)
        self.assertEqual(self.git(*bare, "main"), before)
        self.assertEqual(self.git(*bare, "refs/heads/held-units/" + run.name), head)
        self.assertFalse(state["unpublished_unit"]["on_main"])
        self.assertIn(head, state["unpublished_unit"]["kept_at"])

    def test_planning_checkpoint_preserves_a_held_milestone(self):
        feature = "specs/003-preparation"
        planning_feature = "specs/001-fixture"
        self.specify(planning_feature)
        path = self.workspace / feature / "tasks.md"
        path.write_text(with_milestone(path.read_text()))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan two units with a second feature checkpoint between them")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        bare = ("--git-dir", str(self.hosted), "rev-parse")
        first = self.native_run(feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001")
        result, unit = self.flow("bind", first.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001"])
        before = self.git(*bare, "main")
        self.land(first, feature, "T001", "executed")
        held = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git(*bare, "main"), before)

        planner = self.native_run(
            planning_feature, work_unit=f"{planning_feature}:T001", feature_directory=planning_feature, task_ids="T001",
            revise_spec_result="", specification_review_result="",
        )
        _, state = self.flow("next", planner.name)
        self.assertIn("revise-spec", state["gate"]["step_id"].split(":"))
        spec = f"{planning_feature}/spec.md"
        (self.workspace / spec).write_text("# How to check the fixture file\n")
        self.git("add", spec)
        (planner / "commit-message.txt").write_text("Specify the fixture check\n")
        (planner / "commit-paths.txt").write_text(spec + "\n")
        result, state = self.flow("advance", planner.name, state["occurrence_id"], "revised")
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        candidate = self.git("rev-parse", "HEAD")
        self.assertEqual(self.git("rev-parse", "HEAD^"), held)
        self.assertEqual(self.git(*bare, "main"), before)
        self.assertEqual(self.git(*bare, "refs/heads/held-units/" + first.name), held)
        self.assertEqual(self.git(*bare, "refs/heads/held-units/" + planner.name), candidate)
        self.assertFalse(state["unpublished_unit"]["on_main"])
        self.assertEqual(state["unpublished_unit"]["waits_for_units"], ["2"])
        second = self.native_run(feature, work_unit=f"{feature}:T002", feature_directory=feature, task_ids="T002")
        result, unit = self.flow("bind", second.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T002"])
        self.land(second, feature, "T002", "executed")
        self.assertEqual(self.git(*bare, "main"), self.git("rev-parse", "HEAD"))
        self.assertEqual(self.git("rev-parse", "HEAD^"), candidate)
        for run in (first, planner):
            self.assertFalse((run / "unpublished-unit.json").exists())
            self.assertEqual(
                self.git("--git-dir", str(self.hosted), "for-each-ref", "--format=%(objectname)",
                         "refs/heads/held-units/" + run.name),
                "",
            )

    def test_assignment_continues_a_held_milestone(self):
        self.github_fixture("assignment-waiting-feature")
        feature = "specs/003-preparation"
        path = self.workspace / feature / "tasks.md"
        path.write_text(with_milestone(path.read_text()))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan one milestone across two assignments")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        bare = ("--git-dir", str(self.hosted), "rev-parse", "main")

        def bind(task):
            run = self.native_run(feature, work_unit=f"{feature}:{task}", feature_directory=feature, task_ids=task)
            result, unit = self.flow("bind", run.name)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(unit["tasks"], [task])
            return run

        first = bind("T001")
        before = self.git(*bare)
        self.land(first, feature, "T001", "executed")
        held = self.git("rev-parse", "HEAD")
        result, assignment = self.flow("assign", "dzackgarza/fixture")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(assignment["tasks"], ["T002"], assignment)
        self.assertIsNone(assignment["run_id"])
        second = bind("T002")
        self.assertEqual(self.git(*bare), before)
        self.land(second, feature, "T002", "executed")
        self.assertEqual(self.git(*bare), self.git("rev-parse", "HEAD"))
        self.assertEqual(self.git("rev-parse", "HEAD^"), held)
        self.commission_for_feature(feature, tasks=("T001",))
        result, resumed = self.flow("next", first.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", resumed["gate"]["step_id"].split(":"))
        self.assertNotIn("unpublished_unit", resumed)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "for-each-ref", "--format=%(objectname)", "refs/heads/held-units/" + first.name),
            "",
        )
        result, reviewed = self.flow("advance", first.name, resumed["occurrence_id"], "converged")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("audit-contribution", reviewed["gate"]["step_id"].split(":"))

    def budget_run(self, hours):
        feature = "specs/001-fixture"
        path = self.workspace / feature / "tasks.md"
        path.write_text(with_milestone(TASKS))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Declare the milestone")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(feature)
        result, binding = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        for key in ("paused", "stopped"):
            binding["budget"].pop(key, None)
        binding["budget"]["bound_at"] -= hours * 3600
        (run / "binding.json").write_text(json.dumps(binding) + "\n")
        return run

    def test_bound_unit_over_its_budget_is_visible(self):
        run = self.budget_run(3)
        (run / "state.json").touch()
        _, state = self.flow("next", run.name)
        self.assertEqual(state["used_hours"], 3.0)
        self.assertEqual(
            state["over_budget"],
            {"used_hours": 3.0, "budget_hours": 2.0, "result": "task_too_large"},
        )

    def test_blocked_time_is_not_used(self):
        run = self.budget_run(3)
        _, state = self.flow("next", run.name)
        result, state = self.flow("block", run.name, state["occurrence_id"], "Missing provider")
        self.assertEqual(result.returncode, 0, result.stderr)
        path = run / "binding.json"
        binding = json.loads(path.read_text())
        stop = binding["budget"]["stopped"]
        self.assertEqual(stop["by"], "blocked")
        stop["since"] -= 5400
        path.write_text(json.dumps(binding) + "\n")
        result, state = self.flow("unblock", run.name, state["occurrence_id"], "Provider landed")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(state["used_hours"], 1.5)
        self.assertNotIn("over_budget", state)
        self.assertNotIn("stopped", json.loads(path.read_text())["budget"])

        self.age_activity(run, 1)
        _, state = self.flow("next", run.name)
        self.assertIn("idle_since", state)
        since = json.loads(path.read_text())["budget"]["stopped"]["since"]
        result, state = self.flow("block", run.name, state["occurrence_id"], "Provider withdrawn")
        self.assertEqual(result.returncode, 0, result.stderr)
        (self.workspace / "change").touch()
        _, state = self.flow("next", run.name)
        self.assertNotIn("idle_since", state)
        self.assertEqual(json.loads(path.read_text())["budget"]["stopped"],
                         {"since": since, "by": "blocked"})
        _, resumed = self.flow("unblock", run.name, state["occurrence_id"], "New provider")
        self.assertEqual(resumed["used_hours"], state["used_hours"])

    def age_activity(self, run, hours):
        old = int(time.time()) - 3600 * hours
        for path in [run / "state.json", run / "commit-message.txt", run / "commit-paths.txt",
                     self.workspace / self.git("rev-parse", "--git-path", "index")]:
            if path.exists():
                os.utime(path, (old, old))
        return time.strftime("%Y-%m-%dT%H:%M:%S+00:00", time.gmtime(old))

    def test_idle_time_is_not_used(self):
        run = self.budget_run(5)
        _, initial = self.flow("lanes")
        def lane(index):
            return next(row for rows in index.values() for row in rows if row["run_id"] == run.name)

        expected = self.age_activity(run, 4)
        for _ in range(2):
            _, state = self.flow("next", run.name)
            self.assertEqual(state["idle_since"], expected)
            self.assertEqual(state["used_hours"], 1.0)
        _, listing = self.flow("list")
        self.assertEqual(next(r for r in listing["runs"] if r["run_id"] == run.name)["idle_since"], expected)
        _, index = self.flow("lanes")
        saved = json.loads((run.parent.parent / "lanes.json").read_text())
        for view in (index, saved):
            self.assertEqual(lane(view)["idle_since"], expected)
            self.assertEqual(lane(view)["state"], lane(initial)["state"])
        (self.workspace / "new file").write_text("work\n")
        _, state = self.flow("next", run.name)
        self.assertNotIn("idle_since", state)
        self.assertTrue(0.9 <= state["used_hours"] <= 1.2)
        self.assertNotIn("over_budget", state)
        self.assertNotIn("idle_since", lane(self.flow("lanes")[1]))

    def test_task_scoped_commission_admits_each_unit_of_its_scope(self):
        feature = "specs/001-fixture"
        run = self.native_run(feature)
        self.commission_for_feature(feature, tasks=("T002",))
        refused, _ = self.flow("bind", run.name)
        self.assertEqual(refused.returncode, 1, refused.stdout)
        self.assertIn("no matching valid commission", refused.stderr)
        self.commission_for_feature(feature, tasks=("T001", "T002"))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001"])

    def test_magic_unit_paths_declare_their_files(self):
        feature = "specs/012-magic-paths"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            task_document(
                13,
                [("T001", " ", ":(glob)src/**, plain.txt", [], "Write src", "Read src")],
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan the magic-paths feature")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(feature)
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        for name in ("src/a/b.py", "plain.txt", "other.txt"):
            (self.workspace / name).parent.mkdir(parents=True, exist_ok=True)
            (self.workspace / name).write_text(name + "\n")
            self.git("add", name)
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", str(path))
        (run / "commit-paths.txt").write_text("src/a/b.py\nplain.txt\nother.txt\n")
        (run / "commit-message.txt").write_text("Land T001 in the magic-paths feature\n")
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        trailers = self.git("show", "-s", "--format=%(trailers:only)", "HEAD")
        self.assertIn("Spec-Kit-Undeclared: other.txt\n", trailers + "\n")

    def test_blocked_exact_assignment_cannot_rebind_to_a_later_unit(self):
        feature = "specs/003-preparation"
        run = self.native_run(feature)
        result, first = self.flow("bind", run.name, "--feature", feature)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(first["tasks"], ["T001"])
        original = (run / "binding.json").read_bytes()
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, _ = self.flow("block", run.name, state["occurrence_id"], "Cannot deliver T001")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.commission_for_feature(feature, tasks=("T001", "T002"))
        result, _ = self.flow("bind", run.name, "--feature", feature, "--tasks", "T002")
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual((run / "binding.json").read_bytes(), original)
        self.assertFalse((run / "binding-before-recovery.json").exists())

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
        started = subprocess.run(
            [
                "specify",
                "workflow",
                "run",
                str(REPOSITORY / "spec-kit/workflows/systemic-investigation.yml"),
                "--input",
                f"work_unit={self.issue_for_feature('specs/001-fixture')}",
                "--json",
            ],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=30,
        )
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        investigation_id = json.loads(started.stdout)["run_id"]
        sealed = fixture_commission(
            investigation_run=investigation_id,
            issue=self.issue_for_feature("specs/001-fixture"),
            workflow="owner-sdd",
            checkout=self.workspace.resolve(),
            route={"kind": "next", "run": run_id},
            feature="specs/001-fixture",
            tasks=("T001",),
            delivery={
                "kind": "native-main",
                "remote": "origin",
                "ref": "refs/heads/main",
            },
        )
        (runs / investigation_id / "commission.json").write_text(
            json.dumps(sealed, sort_keys=True) + "\n"
        )
        refused, _ = self.flow("bind", run_id)
        self.assertEqual(refused.returncode, 1, refused.stderr)
        self.assertEqual(
            binding.read_bytes(), (fixture / run_id / "binding.json").read_bytes()
        )

        state.write_text(consumed)
        result, replacement = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            replacement,
            {
                "unit": "1",
                "tasks": ["T001"],
                "paths": ["first/**"],
                "feature": "specs/001-fixture",
                "base_sha": self.git("rev-parse", "HEAD"),
            },
        )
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
        result, _ = self.flow(
            "advance",
            run_id,
            state["occurrence_id"],
            "task_done",
            "--path",
            "other.txt",
            "--message",
            "Invalid path",
        )
        self.assertNotEqual(result.returncode, 0)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")
        self.assertEqual(
            json.loads((run / "state.json").read_text())["status"], "paused"
        )
        result, failed = self.flow(
            "advance",
            run_id,
            state["occurrence_id"],
            "task_done",
            "--path",
            "first/a.txt",
            "--message",
            "T001 Write first/a.txt",
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertIsNotNone(failed, result.stderr)
        self.assertEqual(failed["current_step_id"], "git-commit-execute")
        native = json.loads((run / "state.json").read_text())["step_results"][
            "git-commit-execute"
        ]["output"]
        self.assertEqual(failed["failure_output"], native)
        self.assertIn("explanatory continuation", native["stderr"])
        self.assertIn("Read systematic-debugging", native["stderr"])
        _, again = self.flow("next", run_id)
        self.assertEqual(again["failure_output"], native)
        self.assertEqual(again["bound_unit"]["tasks"], ["T001"])
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), planned
        )
        result, retry = self.flow(
            "resume",
            run_id,
            "--path",
            "first/a.txt",
            "--message",
            "T001 Write first/a.txt",
        )
        self.assertEqual(result.returncode, 1)
        self.assertEqual(
            retry["failure_output"],
            json.loads((run / "state.json").read_text())["step_results"][
                "git-commit-execute"
            ]["output"],
        )
        candidate.write_text("fixed\n")
        result, landed = self.flow(
            "resume",
            run_id,
            "--path",
            "first/a.txt",
            "--message",
            "T001 Write first/a.txt",
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        revision = self.git("rev-parse", "HEAD")
        self.assertNotEqual(revision, planned)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), revision
        )
        self.assertEqual(
            sorted(self.git("show", "--format=", "--name-only", revision).splitlines()),
            ["first/a.txt", "specs/001-fixture/tasks.md"],
        )
        self.assertIn(
            "Spec-Kit-Tasks: T001", self.git("show", "-s", "--format=%B", revision)
        )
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
        self.assertIn("still lists unit 1", result.stderr)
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

        self.commission_for_feature("specs/001-fixture", tasks=("T002",))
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

    def commit_worker_delivery(self, trailer=None):
        tasks = self.workspace / "specs/001-fixture/tasks.md"
        tasks.write_text(tasks.read_text().replace("- [ ] T001", "- [X] T001"))
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("first\n")
        self.git("add", str(tasks), "first/a.txt")
        args = ["commit", "-qm", "T001 Write first/a.txt"]
        if trailer:
            args.extend(["--trailer", trailer])
        self.git(*args)
        return self.git("rev-parse", "HEAD")

    def test_bound_existing_delivery_requires_budget_trailer(self):
        self.git("config", "speckit.nativeGit", "false")
        run = self.budget_run(2)
        _, state = self.flow("next", run.name)
        landed = self.commit_worker_delivery()
        result, _ = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("Spec-Kit-Budget:", result.stdout + result.stderr)
        self.assertEqual(self.git("rev-parse", "HEAD"), landed)
        self.assertTrue((run / "binding.json").is_file())
        self.assertFalse((run / "units.jsonl").exists())

    def test_existing_delivery_with_trailer_keeps_hours(self):
        self.git("config", "speckit.nativeGit", "false")
        run = self.budget_run(2)
        _, state = self.flow("next", run.name)
        trailer = state["budget_trailer"]
        self.assertEqual(trailer, "Spec-Kit-Budget: v1.1 2.0h/2h")
        landed = self.commit_worker_delivery(trailer)
        self.assertIn(trailer, self.git("show", "-s", "--format=%B", landed))
        result, _ = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(json.loads((run / "units.jsonl").read_text()), {
            "unit": "1", "tasks": ["T001"], "sha": landed, "completed_commits": 0,
            "milestone": "v1.1", "used_hours": 2.0, "budget_hours": 2,
        })

    def check_legacy_delivery(self, blocked):
        self.git("config", "speckit.nativeGit", "false")
        run = self.budget_run(2)
        _, state = self.flow("next", run.name)
        path = run / "binding.json"
        binding = json.loads(path.read_text())
        budget = binding["budget"]
        budget.pop("trailer_required")
        budget.update(paused=900, earlier_hours=0.5)
        stop = int(budget["bound_at"]) + 4500
        if blocked:
            budget["stopped"] = {"since": stop, "by": "blocked"}
        path.write_text(json.dumps(binding) + "\n")
        self.env["GIT_COMMITTER_DATE"] = f"@{stop + (1800 if blocked else 0)} +0000"
        try:
            landed = self.commit_worker_delivery()
        finally:
            del self.env["GIT_COMMITTER_DATE"]
        self.assertNotIn("Spec-Kit-Budget:", self.git("show", "-s", "--format=%B", landed))
        result, _ = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(self.git("rev-parse", "HEAD"), landed)
        self.assertEqual(
            json.loads((run / "units.jsonl").read_text()),
            {"unit": "1", "tasks": ["T001"], "sha": landed, "completed_commits": 0,
             "milestone": "v1.1", "used_hours": 1.5, "budget_hours": 2},
        )
        self.assertFalse((run / "binding.json").exists())
        self.assertEqual(state["budget_trailer"], "Spec-Kit-Budget: v1.1 2.0h/2h")

    def test_existing_delivery_recovers_hours_from_commit_time(self):
        self.check_legacy_delivery(blocked=False)

    def test_legacy_delivery_during_open_pause(self):
        self.check_legacy_delivery(blocked=True)

    def test_existing_delivery_records_each_unit_that_the_worker_committed(self):
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run("specs/001-fixture")
        run_id = run.name
        _, state = self.flow("next", run_id)
        tasks = self.workspace / "specs/001-fixture/tasks.md"

        def land(task, message, *paths):
            tasks.write_text(
                tasks.read_text().replace(f"- [ ] {task}", f"- [X] {task}")
            )
            self.git("add", str(tasks), *paths)
            self.git("commit", "-q", "-m", message)
            return self.git("rev-parse", "HEAD")

        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("first\n")
        first = land("T001", "T001 Write first/a.txt", "first/a.txt")
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text(
            "first/a.txt\nspecs/001-fixture/tasks.md\n"
        )
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), first)
        self.assertEqual(
            json.loads((run / "units.jsonl").read_text()),
            {"unit": "1", "tasks": ["T001"], "sha": first, "completed_commits": 0},
        )
        self.assertFalse((run / "binding.json").exists())

        self.commission_for_feature("specs/001-fixture", tasks=("T002",))
        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            json.loads((run / "binding.json").read_text())["tasks"], ["T002"]
        )
        (self.workspace / "second.txt").write_text("second\n")
        second = land("T002", "T002 Write second.txt", "second.txt")
        result, state = self.flow("advance", run_id, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(
            [
                json.loads(line)
                for line in (run / "units.jsonl").read_text().splitlines()
            ],
            [
                {"unit": "1", "tasks": ["T001"], "sha": first, "completed_commits": 0},
                {"unit": "2", "tasks": ["T002"], "sha": second, "completed_commits": 1},
            ],
        )
        self.assertFalse((run / "binding.json").exists())

    def test_existing_delivery_checks_the_unit_that_the_worker_committed(self):
        self.git("config", "speckit.nativeGit", "false")
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, _ = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)

        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done"
        )
        self.assertEqual(
            (result.returncode, state["current_step_id"]),
            (1, "git-commit-execute"),
            state,
        )
        self.assertIn("does not check T001", self.step_error(run))

        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("first\n")
        (self.workspace / "second.txt").write_text("second\n")
        self.git("add", "first/a.txt", "second.txt")
        self.tick("T001")
        self.git("commit", "-q", "-m", "T001 Write both files")
        result, _ = self.flow("resume", run_id)
        self.assertEqual(result.returncode, 1, result.stdout)
        self.assertIn(
            "second.txt belongs to unit 2, which has not landed", self.step_error(run)
        )
        self.assertFalse((run / "units.jsonl").exists())
        self.assertTrue((run / "binding.json").exists())

    def test_assignment_routes_no_plan_investigation_then_reviewed_repair(self):
        repository = "dzackgarza/fixture"
        self.github_fixture("assignment-no-plan")
        result, selection = self.flow("assign", repository)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIsNotNone(selection.get("command"), selection)
        issue = selection["issue"]
        self.assertEqual(issue, f"{repository}#20", selection)
        slug, number = issue.rsplit("#", 1)
        self.assertTrue(
            selection["command"].startswith(
                "speckit-flow start --workflow systemic-investigation"
            ),
            selection,
        )
        self.assertIn(issue, selection["command"])
        result, investigation = self.flow(*shlex.split(selection["command"])[1:])
        self.assertEqual(result.returncode, 0, result.stderr)
        investigation_id = investigation["run_id"]
        feature = "specs/099-noplan"
        sealed = fixture_commission(
            investigation_run=investigation_id,
            issue=issue,
            workflow="owner-sdd",
            checkout=self.workspace.resolve(),
            route={
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": issue,
                "feature": feature,
                "tasks": ["T001"],
            },
            feature=feature,
            tasks=("T001",),
            delivery={
                "kind": "native-main",
                "remote": "origin",
                "ref": "refs/heads/main",
            },
        )
        investigation_dir = (
            self.workspace / ".specify/workflows/runs" / investigation_id
        )
        (investigation_dir / "commission.json").write_text(
            json.dumps(sealed, sort_keys=True) + "\n"
        )
        result, selection = self.flow("assign", repository)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(selection.get("issue"), issue, selection)
        self.assertIn("start", selection["command"])
        self.assertNotIn("systemic-investigation", selection["command"])
        plan = self.workspace / feature
        plan.mkdir()
        (plan / "tasks.md").write_text(
            task_document(
                int(number),
                [
                    (
                        "T001",
                        " ",
                        "first/**",
                        [],
                        "Write first/a.txt",
                        "Read the first file",
                    )
                ],
            ).replace("dzackgarza/fixture", slug)
        )
        (plan / "spec.md").write_text("# Specification\n")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(plan))
        self.git("commit", "-qm", "Plan the fixture issue")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.specify(feature)
        start = ["speckit-flow", "start", "--feature", feature, "--tasks", "T001", issue]
        _, planned = self.flow("assign", repository)
        self.assertEqual(shlex.split(planned["command"]), start, planned)
        order = investigation_dir / "commission.json"
        content = order.read_text()
        order.unlink()
        _, planned = self.flow("assign", repository)
        self.assertEqual(
            planned["command"], f"speckit-flow next {investigation_id}", planned
        )
        order.write_text(content)
        result, state = self.flow(*shlex.split(selection["command"])[1:])
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, state = self.flow(
            "advance", run_id, state["occurrence_id"], TO_EXECUTE[0]
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        result, _ = self.flow("bind", run_id, "--feature", feature)
        self.assertEqual(result.returncode, 0, result.stderr)
        for verdict in TO_EXECUTE[1:]:
            result, state = self.flow(
                "advance", run_id, state["occurrence_id"], verdict
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        reviewed = json.loads((run / "state.json").read_text())["step_results"]
        self.assertEqual(
            reviewed["review-product-design"]["output"]["choice"], "accepted"
        )
        self.assertEqual(
            reviewed["review-specification"]["output"]["choice"], "aligned"
        )
        (self.workspace / "first").mkdir(exist_ok=True)
        (self.workspace / "first/a.txt").write_text("first\n")
        tasks_path = plan / "tasks.md"
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "first/a.txt", str(tasks_path))
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text("first/a.txt\n")
        result, state = self.flow("advance", run_id, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        tested = self.git("rev-parse", "HEAD")
        self.git("fetch", "-q", "origin", "main")
        self.git("merge-base", "--is-ancestor", tested, "FETCH_HEAD")
        self.assertIn(
            "Spec-Kit-Tasks: T001",
            self.git("show", "-s", "--format=%B", tested),
        )

    def test_suffixed_planner_task_binds_in_declared_order(self):
        self.commission_for_feature("specs/002-suffixed")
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
        self.commission(
            "dzackgarza/fixture#1",
            route={
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": "dzackgarza/fixture#1",
                "feature": None,
                "tasks": [],
            },
            investigation_identity="fixture red regression",
        )
        result, state = self.flow("start", "fixture red regression")
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "bug"
        )
        self.assertIn("reproduce", state["gate"]["step_id"].split(":"), state)
        (self.workspace / "regression.txt").write_text("red\n")
        self.git("add", "regression.txt")
        (run / "commit-message.txt").write_text(
            "Reproduce the fixture defect\n\nRegression: grep -q green regression.txt\n"
        )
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

    def test_a_landed_unit_prepares_from_the_task_list_at_the_head(self):
        path = self.workspace / "specs/003-preparation/tasks.md"
        corrected = path.read_text()
        self.env["SPECKIT_TRIVIAL"] = "1"
        path.write_text(corrected.replace("Focused preparation: just _prepare-focused\n", ""))
        self.git("commit", "-qm", "Plan without a preparation", str(path))
        self.git("push", "-q", "origin", "main")
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run("specs/003-preparation")
        result, binding = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])
        path.write_text(corrected.replace("- [ ] T001", "- [x] T001"))
        self.git("commit", "-qm", "Correct and land the bound unit", str(path))
        self.env.pop("SPECKIT_TRIVIAL")
        _, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "prepare_focused")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        attempt = json.loads((run / "focused-preparation.jsonl").read_text())
        self.assertEqual((attempt["command"], attempt["exit_code"]), (["just", "_prepare-focused"], 0))

    def test_bug_route_prepares_focused_tests_before_its_red_proof(self):
        self.commission(
            "dzackgarza/fixture#1",
            route={
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": "dzackgarza/fixture#1",
                "feature": None,
                "tasks": [],
            },
            investigation_identity="fixture red preparation",
        )
        result, state = self.flow("start", "fixture red preparation")
        self.assertEqual(result.returncode, 0, result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "bug"
        )
        self.assertIn("reproduce", state["gate"]["step_id"].split(":"), state)
        planned = self.git("rev-parse", "HEAD")
        self.assertFalse((self.workspace / "built").exists())
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "prepare_focused"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("reproduce", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        attempt = json.loads((run / "focused-preparation.jsonl").read_text())
        self.assertEqual(
            (attempt["command"], attempt["exit_code"]), (["just", "_prepare-test"], 0)
        )
        focused = subprocess.run(
            ["just", "test-focused"],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=65,
        )
        self.assertEqual(focused.returncode, 0, focused.stderr)
        self.assertEqual(focused.stdout.strip(), "focused assertion ran")
        (self.workspace / "regression.txt").write_text("red\n")
        self.git("add", "regression.txt")
        (run / "commit-message.txt").write_text(
            "Reproduce the fixture defect\n\nRegression: grep -q green regression.txt\n"
        )
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "red_verified"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            self.git("show", "-s", "--format=%s", "HEAD"),
            "Reproduce the fixture defect",
        )

    def test_investigation_intake_prepares_focused_tests(self):
        result, state = self.flow(
            "start", "--workflow", "systemic-investigation", "dzackgarza/fixture#1"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        planned = self.git("rev-parse", "HEAD")
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "prepare_focused"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("intake", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertTrue((self.workspace / "built").is_file())
        attempt = json.loads((run / "focused-preparation.jsonl").read_text())
        self.assertEqual(
            (attempt["command"], attempt["exit_code"]), (["just", "_prepare-test"], 0)
        )

    def test_route_without_task_list_prepares_its_focused_tests(self):
        state = self.to_execute("fixture source preparation", ("source",))
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        planned = self.git("rev-parse", "HEAD")
        result, state = self.flow(
            "advance", state["run_id"], state["occurrence_id"], "prepare_focused"
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertTrue((self.workspace / "built").is_file())
        attempt = json.loads((run / "focused-preparation.jsonl").read_text())
        self.assertEqual(
            (attempt["command"], attempt["exit_code"]), (["just", "_prepare-test"], 0)
        )

    def test_native_main_preflight_precedes_mutation(self):
        self.commission_for_feature("specs/002-suffixed")
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        runs = self.workspace / ".specify/workflows/runs"

        def run_count():
            return len(list(runs.glob("*/state.json")))

        def snapshot():
            return {
                name: (run / name).read_bytes()
                for name in (
                    "holder",
                    "handed",
                    "binding.json",
                    "state.json",
                    "operation-contract.json",
                )
                if (run / name).is_file()
            }

        before_count = run_count()
        self.git("switch", "--detach", "HEAD")
        result, _ = self.flow("start", "specs/002-suffixed")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("native-main", result.stderr)
        self.assertEqual(run_count(), before_count)
        before = snapshot()
        result, inspected = self.flow("next", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(snapshot(), before)
        result, _ = self.flow("next", run_id, "--holder", "ses_nativepreflight01")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("native-main", result.stderr)
        self.assertNotIn("assignment", result.stdout)
        self.assertEqual(snapshot(), before)
        result, _ = self.flow("bind", run_id)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("native-main", result.stderr)
        self.assertEqual(snapshot(), before)
        self.assertFalse((run / "binding.json").exists())
        self.git("switch", "main")
        result, _ = self.flow("next", run_id, "--holder", "ses_nativepreflight01")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((run / "holder").read_text(), "ses_nativepreflight01\n")
        self.git("switch", "--detach", "HEAD")
        failed = json.loads((run / "state.json").read_text())
        failed["status"] = "failed"
        failed["current_step_id"] = "git-commit-execute"
        (run / "state.json").write_text(json.dumps(failed))
        before = snapshot()
        result, _ = self.flow("resume", run_id)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("native-main", result.stderr)
        self.assertEqual(snapshot(), before)

    def test_isolated_branch_start_is_refused_and_preserves_local_main(self):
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
        self.commission(
            "dzackgarza/fixture#1",
            route={
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": "dzackgarza/fixture#1",
                "feature": None,
                "tasks": [],
            },
            investigation_identity="fixture isolated branch start",
        )
        runs = self.workspace / ".specify/workflows/runs"
        before_count = len(list(runs.glob("*/state.json")))
        result, _ = self.flow("start", "fixture isolated branch start")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("native-main", result.stderr)
        self.assertEqual(len(list(runs.glob("*/state.json"))), before_count)
        self.assertEqual(self.git("symbolic-ref", "--short", "HEAD"), "isolated")
        self.assertEqual(self.git("rev-parse", "main"), local_main)
        self.assertEqual(
            (main_checkout / "dirty.txt").read_text(), "preserve this dirty file\n"
        )

    def test_commit_message_file_selects_and_blocks_native_unit_acceptance(self):
        feature = "specs/049-systemic-issue-investigation"
        feature_dir = self.workspace / feature
        feature_dir.mkdir(parents=True)
        (feature_dir / "tasks.md").write_text(
            task_document(
                141,
                [
                    (
                        "T001",
                        " ",
                        "first/**",
                        [],
                        "Write first/a.txt",
                        "Read the first file",
                    ),
                ],
            )
        )
        self.git("add", str(feature_dir / "tasks.md"))
        subprocess.run(
            [
                "git",
                "-c",
                "core.hooksPath=/dev/null",
                "commit",
                "-q",
                "-m",
                "Plan systemic fixture",
            ],
            cwd=self.workspace,
            env=self.env,
            check=True,
        )
        subprocess.run(
            ["git", "-c", "core.hooksPath=/dev/null", "push", "-q", "origin", "main"],
            cwd=self.workspace,
            env=self.env,
            check=True,
        )
        record = self.workspace / "acceptance-record.txt"
        accept_fail = self.workspace / "accept-should-fail"
        justfile = self.workspace / "justfile"
        real_justfile = (REPOSITORY / "justfile").read_text()
        marker = "[private]\ntest-native-unit-acceptance:"
        start = real_justfile.index(marker)
        end = real_justfile.index("\n[private]\n_accept-049-t001:", start)
        dispatcher = real_justfile[start:end].strip() + "\n"
        justfile.write_text(
            justfile.read_text()
            + "\ntest-commit: test-native-unit-acceptance\n"
            + dispatcher
            + (
                "_accept-049-t001:\n"
                '    @printf \'run=%s step=%s message=%s\\n\' "$SPECKIT_GIT_RUN" "$SPECKIT_GIT_STEP" "$SPECKIT_COMMIT_MESSAGE_FILE" >> acceptance-record.txt\n'
                '    @test -n "$SPECKIT_COMMIT_MESSAGE_FILE" && test -f "$SPECKIT_COMMIT_MESSAGE_FILE"\n'
                "    @if test -f accept-should-fail; then exit 17; fi\n"
            )
        )
        hook = self.workspace / ".git/hooks/pre-commit"
        hook.write_text(
            "#!/bin/sh\n"
            f"python3 '{HELPER}' guard-commit || exit $?\n"
            "exec just test-commit\n"
        )
        hook.chmod(0o755)
        run = self.native_run(feature)
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        run_id = state["run_id"]
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("first\n")
        tasks_path = feature_dir / "tasks.md"
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text("first/a.txt\n")
        result, binding = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])
        self.assertEqual(binding["feature"], feature)
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "first/a.txt", str(tasks_path))
        planned = self.git("rev-parse", "HEAD")
        bound_bytes = (run / "binding.json").read_bytes()
        staged = sorted(self.git("diff", "--cached", "--name-only").splitlines())
        message_path = Path(
            self.git(
                "rev-parse",
                "--path-format=absolute",
                "--git-path",
                "speckit-unit-message",
            )
        )
        accept_fail.write_text("fail\n")
        result, failed = self.flow(
            "advance", run_id, state["occurrence_id"], "task_done"
        )
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual((run / "binding.json").read_bytes(), bound_bytes)
        self.assertFalse((run / "units.jsonl").exists())
        self.assertEqual(
            sorted(self.git("diff", "--cached", "--name-only").splitlines()), staged
        )
        self.assertFalse(message_path.exists())
        lines = record.read_text().splitlines()
        self.assertEqual(len(lines), 1)
        self.assertIn(f"run={run_id}", lines[0])
        self.assertIn("step=git-commit-execute", lines[0])
        self.assertIn(f"message={message_path}", lines[0])
        accept_fail.unlink()
        result, landed = self.flow("resume", run_id)
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        revision = self.git("rev-parse", "HEAD")
        self.assertNotEqual(revision, planned)
        self.assertIn(
            "Spec-Kit-Tasks: T001", self.git("show", "-s", "--format=%B", revision)
        )
        self.assertFalse((run / "binding.json").exists())
        self.assertEqual(json.loads((run / "units.jsonl").read_text())["sha"], revision)
        self.assertFalse(message_path.exists())
        self.assertEqual(len(record.read_text().splitlines()), 2)

        def dispatch(run_value, message, step="git-commit-execute"):
            message_file = self.workspace / "dispatch-message.txt"
            message_file.write_text(message)
            env = {
                **self.env,
                "SPECKIT_GIT_STEP": step,
                "SPECKIT_GIT_RUN": run_value,
                "SPECKIT_COMMIT_MESSAGE_FILE": str(message_file),
            }
            return subprocess.run(
                ["just", "test-native-unit-acceptance"],
                cwd=self.workspace,
                env=env,
                capture_output=True,
                text=True,
                timeout=60,
            )

        def trailers(run_value, tasks):
            return (
                "Subject\n\n"
                f"Spec-Kit-Run: {run_value}\n"
                "Spec-Kit-Step: git-commit-execute\n"
                f"Spec-Kit-Tasks: {tasks}\n"
            )

        fake_run = "abc123"
        fake_dir = self.workspace / ".specify/workflows/runs" / fake_run
        fake_dir.mkdir(parents=True)
        (fake_dir / "binding.json").write_text(
            json.dumps({"tasks": ["T001"], "feature": feature})
        )
        before = len(record.read_text().splitlines())
        accepted = dispatch(fake_run, trailers(fake_run, "T001"))
        self.assertEqual(accepted.returncode, 0, accepted.stderr)
        self.assertEqual(len(record.read_text().splitlines()), before + 1)
        mismatched = dispatch(fake_run, trailers(fake_run, "T999"))
        self.assertNotEqual(mismatched.returncode, 0)
        missing = subprocess.run(
            ["just", "test-native-unit-acceptance"],
            cwd=self.workspace,
            env={
                **self.env,
                "SPECKIT_GIT_STEP": "git-commit-execute",
                "SPECKIT_GIT_RUN": fake_run,
                "SPECKIT_COMMIT_MESSAGE_FILE": str(
                    self.workspace / "missing-message.txt"
                ),
            },
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertNotEqual(missing.returncode, 0)
        planning = dispatch(
            fake_run, trailers(fake_run, "T001"), step="git-commit-tasks"
        )
        self.assertEqual(planning.returncode, 0, planning.stderr)
        (fake_dir / "binding.json").write_text(
            json.dumps({"tasks": ["T001"], "feature": "specs/001-fixture"})
        )
        unrelated = dispatch(fake_run, trailers(fake_run, "T001"))
        self.assertEqual(unrelated.returncode, 0, unrelated.stderr)
        no_task = dispatch("def456", "Subject\n")
        self.assertEqual(no_task.returncode, 0, no_task.stderr)
        self.assertEqual(len(record.read_text().splitlines()), before + 1)
        self.assertEqual(self.git("rev-parse", "HEAD"), revision)


if __name__ == "__main__":
    unittest.main()
