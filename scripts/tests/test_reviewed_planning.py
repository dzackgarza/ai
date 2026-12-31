import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

import clerk_fixture
from task_fixture import REPOSITORY, TASKS, TO_EXECUTE, TaskFixture, task_document, with_milestone


class ReviewedPlanningTest(TaskFixture):
    def test_plan_only_assignment_ends_at_reviewed_plan_without_execution(self):
        self.commission_for_feature("specs/001-fixture")
        result, state = self.flow("start", "specs/001-fixture")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([row["run"] for row in self.owners()], [state["run_id"]])
        self.assertEqual(list(state["review_gates"]), ["the_clerk_has_it_reviewed"])
        reviews = state["review_gates"]["the_clerk_has_it_reviewed"]
        self.assertLessEqual(
            {"review-product-design", "review-specification", "review-plan", "analyze"}, set(reviews["gates"]))
        rules = dict.fromkeys(reviews["gates"], reviews["rule"])
        taken, shown = self.flow("next", state["run_id"], "--holder", "other-session")
        self.assertEqual(taken.returncode, 0, taken.stderr)
        self.assertEqual(shown["review_gates"], state["review_gates"])
        for verdict in (TO_EXECUTE[0], "plan_only", *TO_EXECUTE[2:]):
            self.assertEqual(state.get("reviewer"), rules.get(state["gate"]["step_id"].split(":")[-1]), state)
            self.assertNotIn("execute", state["gate"]["step_id"].split(":"), state)
            result, state = self.flow(
                "advance", state["run_id"], state["occurrence_id"], verdict
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        record = json.loads((run / "state.json").read_text())
        self.assertEqual(record["status"], "completed", record)
        self.assertEqual(
            record["step_results"]["authorization"]["output"]["choice"], "plan_only"
        )
        self.assertNotIn("execute", record["step_results"])
        self.assertEqual(self.owners(), [])
        self.assertNotIn("deliver", record["step_results"])

    def unattended(self):
        place = Path(tempfile.mkdtemp(prefix="c-"))
        self.addCleanup(shutil.rmtree, place)
        return place / "c", clerk_fixture.establish(place / "c")

    def filing(self, run, register, settings):
        env = {**self.env, **settings}

        def advance(gate, result):
            state = json.loads(clerk_fixture.flow(register, self.workspace, env, "next", run.name).stdout)
            self.assertIn(gate, state["gate"]["step_id"].split(":"), state)
            return clerk_fixture.flow(register, self.workspace, env, "advance", run.name, state["occurrence_id"], result)

        def reviewed(verdict):
            filed = clerk_fixture.design(register, self.workspace, run.name, env, verdict, text=None)
            self.assertEqual(filed.returncode, 0, filed.stderr)
            return json.loads(filed.stdout)["outcome"]

        return advance, reviewed

    def unsettled_analysis(self, authorization):
        run = self.native_run("specs/001-fixture", analyze_result="", authorization_result=authorization)
        register, settings = self.unattended()
        advance, reviewed = self.filing(run, register, settings)
        self.assertIn("no review of the present documents", advance("analyze", "consistent").stderr)
        text = self.workspace / "specs/001-fixture/spec.md"

        def correct(line):
            text.write_text(text.read_text() + f"\n{line}\n")
            self.git("add", str(text))
            (run / "commit-message.txt").write_text("Correct the specification\n")

        for number in range(1, 4):
            if number < 3:
                self.assertEqual(reviewed("tasks_appended"), "adverse")
                self.assertIn("was adverse", advance("analyze", "consistent").stderr)
            returned = advance("analyze", "repair")
            self.assertEqual(returned.returncode, 0, returned.stdout + returned.stderr)
            correct(f"Correction {number}.")
            repaired = advance("repair-artifacts", "repaired")
            self.assertEqual(repaired.returncode, 0, repaired.stdout + repaired.stderr)
        return register, advance, reviewed, correct

    def goes_on(self, closed):
        self.assertEqual(closed.returncode, 0, closed.stdout + closed.stderr)
        self.assertNotIn("analysis-not-converged", json.loads(closed.stdout)["current_step_id"])
        self.assertIn("The last correction.", self.git("show", "HEAD:specs/001-fixture/spec.md"))

    def test_the_analysis_of_the_documents_ends_only_on_filed_reviews(self):
        register, advance, reviewed, correct = self.unsettled_analysis("implement")
        self.assertIn("2 finished reviews", advance("analysis-not-converged", "continue").stderr)
        self.assertEqual(reviewed("tasks_appended"), "adverse")
        subject = [entry["subject"] for entry in clerk_fixture.entries(register) if "subject" in entry][-1]
        self.assertEqual(subject["phase"], "analysis")
        self.assertIn("tasks.md", subject["files"])
        correct("The last correction.")
        self.goes_on(advance("analysis-not-converged", "continue"))

    def test_a_plan_without_a_later_reviewer_ends_only_on_an_aligned_analysis(self):
        _, advance, reviewed, correct = self.unsettled_analysis("plan_only")
        self.assertEqual(reviewed("tasks_appended"), "adverse")
        self.assertIn("no later review reads the open findings", advance("analysis-not-converged", "continue").stderr)
        correct("The last correction.")
        self.assertEqual(reviewed("aligned"), "aligned")
        self.goes_on(advance("analysis-not-converged", "continue"))

    def test_a_specification_corrected_after_its_last_review_is_committed(self):
        run = self.native_run("specs/001-fixture", specification_review_result="")
        advance, reviewed = self.filing(run, self.register, {})
        text = self.workspace / "specs/001-fixture/spec.md"
        for number in range(1, 5):
            if number > 1:
                self.assertEqual(reviewed("tasks_appended"), "adverse")
            text.write_text(text.read_text() + f"\nCorrection {number}.\n")
        self.git("add", str(text))
        (run / "commit-message.txt").write_text("Correct the specification\n")
        closed = advance("review-specification", "not_converged")
        self.assertEqual(closed.returncode, 0, closed.stdout + closed.stderr)
        self.assertNotIn("confirm-specification-review", json.loads(closed.stdout)["current_step_id"])
        self.assertIn("Correction 4.", self.git("show", "HEAD:specs/001-fixture/spec.md"))

    def test_a_run_goes_on_only_with_the_committed_text_that_its_review_read(self):
        run = self.native_run("specs/001-fixture", analyze_result="")
        text = self.workspace / "specs/001-fixture/spec.md"
        committed = text.read_text()

        def commit():
            self.git("add", str(text))
            self.git("commit", "-q", "--no-verify", "-m", "Correct the specification")

        def refused(result):
            self.assertNotEqual(result.returncode, 0)
            record = json.loads((run / "state.json").read_text())
            self.assertEqual(record["status"], "failed", record)
            return record["step_results"]["confirm-analysis-review"]["output"]["stderr"]

        text.write_text(committed + "\nThe reviewer reads this line.\n")
        _, state = self.flow("next", run.name)
        result, _ = self.flow("advance", run.name, state["occurrence_id"], "consistent")
        problem = refused(result)
        self.assertIn("HEAD does not hold the reviewed text", problem)
        self.assertIn("specs/001-fixture/spec.md", problem)
        text.write_text(committed + "\nNo reviewer read this line.\n")
        commit()
        attendant = self.register / "attendant"
        attendant.rename(self.register / "away")
        self.assertIn("no review of the present documents", refused(self.flow("resume", run.name)[0]))
        (self.register / "away").rename(attendant)
        filed = clerk_fixture.design(self.register, self.workspace, run.name, self.env, text=None)
        self.assertEqual(json.loads(filed.stdout)["outcome"], "aligned", filed.stderr)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertNotIn("confirm-analysis-review", state["current_step_id"])

    def test_plan_only_run_outside_native_git_ends_with_its_plan_on_main(self):
        feature = "specs/001-fixture"
        self.git("config", "speckit.nativeGit", "false")
        run = self.native_run(
            feature,
            intake_result="revise",
            authorization_result="plan_only",
            plan_result="retained",
            speckit_review_plan_verdict="approve",
            checklist_result="checked",
        )
        plan = self.workspace / feature / "spec.md"
        plan.write_text(plan.read_text() + "\nThe service keeps its record.\n")
        self.git("add", str(plan))
        _, state = self.flow("next", run.name)
        self.assertEqual(state["gate"]["step_id"].split(":")[-1], "tasks", state)

        def failure(step):
            record = json.loads((run / "state.json").read_text())
            self.assertEqual(record["status"], "failed")
            return record["step_results"][step]["output"]["stderr"]

        result, _ = self.flow("advance", run.name, state["occurrence_id"], "tasked")
        self.assertNotEqual(result.returncode, 0)
        error = failure("git-commit-tasks")
        self.assertIn(f"{feature}/spec.md", error)
        self.assertIn("git push origin HEAD:main", error)
        self.git("commit", "-q", "-m", "Plan the record of the service")
        revision = self.git("rev-parse", "HEAD")
        result, _ = self.flow("resume", run.name)
        self.assertNotEqual(result.returncode, 0)
        self.assertIn(revision, failure("git-push-tasks"))
        self.git("push", "-q", "origin", "HEAD:main")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        record = json.loads((run / "state.json").read_text())
        self.assertEqual(
            json.loads(record["step_results"]["git-push-tasks"]["output"]["stdout"]),
            {"published": revision},
        )
        self.assertNotIn("execute", record["step_results"])

    def test_implement_assignment_still_reaches_execution(self):
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        record = json.loads((run / "state.json").read_text())
        self.assertEqual(
            record["step_results"]["authorization"]["output"]["choice"], "implement"
        )

    def test_decomposition_publishes_only_the_reviewed_split(self):
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        parent = state["run_id"]
        runs = self.workspace / ".specify/workflows/runs"
        result, _ = self.flow("bind", parent)
        self.assertEqual(result.returncode, 0, result.stderr)
        (runs / parent / "too-large-T001.md").write_text(
            "T001 did not land after two approaches.\n"
        )
        result, state = self.flow(
            "advance", parent, state["occurrence_id"], "task_too_large"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("await-decomposition", state["gate"]["step_id"].split(":"), state)
        waiting = state

        def child(*extra):
            result, child_state = self.flow(
                "start",
                "--workflow",
                "decompose",
                *extra,
                "--parent",
                parent,
                "--feature",
                "specs/001-fixture",
                "--tasks",
                "T001",
                "decompose",
            )
            self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
            run = child_state["run_id"]
            (runs / run / "decomposition.md").write_text(
                "Unit. T001 Read the first file.\n\nSubtasks:\n"
                "1. T011 from T001: write first/a.txt.\n2. T012 from T001: read the first file.\n"
            )
            for verdict in ("decomposed", "accepted"):
                if verdict == "accepted":
                    unread = subprocess.run(
                        ["speckit-flow", "advance", run, child_state["occurrence_id"], verdict],
                        cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=120,
                    )
                    self.assertNotEqual(unread.returncode, 0, unread.stdout)
                result, child_state = self.flow(
                    "advance", run, child_state["occurrence_id"], verdict
                )
                self.assertEqual(result.returncode, 0, result.stderr)
            subject = next(entry["subject"] for entry in clerk_fixture.entries(self.register)
                if run in entry.get("subject", {}).get("runs", []))
            self.assertEqual(subject["phase"], "decomposition")
            self.assertLessEqual({"decomposition.md", "too-large.md", "tasks.md"}, set(subject["files"]))
            self.assertIn(
                "write-tasks", child_state["gate"]["step_id"].split(":"), child_state
            )
            return run, child_state

        split = task_document(
            1,
            [
                (
                    "T011",
                    " ",
                    "first/a.txt",
                    [],
                    "Write first/a.txt",
                    "Write the first file",
                ),
                (
                    "T012",
                    " ",
                    "first/**",
                    ["T011"],
                    "Read first/a.txt",
                    "Read the first file, and the second check",
                ),
                (
                    "T002",
                    " ",
                    "second.txt",
                    ["T012"],
                    "Write second.txt",
                    "Read both files",
                ),
            ],
        )
        tasks_path = self.workspace / "specs/001-fixture/tasks.md"
        published = self.git("ls-remote", str(self.hosted), "refs/heads/main").split()[
            0
        ]
        run, child_state = child()
        (runs / run / "commit-message.txt").write_text(
            "Split T001 into T011 and T012\n"
        )
        reviewed = (runs / run / "decomposition.md").read_text()
        (runs / run / "decomposition.md").write_text(reviewed + "3. T013 from T001: more.\n")
        changed, _ = self.flow("advance", run, child_state["occurrence_id"], "written")
        self.assertIn("is not the text that the review accepted", changed.stderr)
        (runs / run / "decomposition.md").write_text(reviewed)
        result, child_state = self.flow(
            "advance", run, child_state["occurrence_id"], "written"
        )
        child_record = json.loads((runs / run / "state.json").read_text())
        self.assertEqual(child_record["status"], "failed", child_record)
        self.assertIn(
            "index is empty",
            child_record["step_results"]["git-commit-write-tasks"]["output"]["stderr"],
        )
        self.assertEqual(
            self.git("ls-remote", str(self.hosted), "refs/heads/main").split()[0],
            published,
        )
        refused, _ = self.flow(
            "advance",
            parent,
            waiting["occurrence_id"],
            "decomposed",
            "--decomposition",
            run,
        )
        self.assertNotEqual(refused.returncode, 0, refused.stdout)

        def attempt(document, *extra_paths):
            tasks_path.write_text(document)
            self.git("add", "specs/001-fixture/tasks.md", *extra_paths)
            (runs / run / "commit-message.txt").write_text(
                "Split T001 into T011 and T012\n"
            )
            self.flow("resume", run)
            record = json.loads((runs / run / "state.json").read_text())
            self.git("reset", "-q")
            tasks_path.write_text(
                TASKS if record["status"] != "completed" else tasks_path.read_text()
            )
            return record

        (self.workspace / "unrelated.txt").write_text("partial work\n")
        record = attempt(split, "unrelated.txt")
        self.assertEqual(record["status"], "failed")
        self.assertIn(
            "unrelated.txt",
            record["step_results"]["git-commit-write-tasks"]["output"]["stderr"],
        )
        record = attempt(split.replace("T011", "T019"))
        self.assertEqual(record["status"], "failed")
        self.assertIn(
            "T019", record["step_results"]["git-commit-write-tasks"]["output"]["stderr"]
        )
        record = attempt(
            split.replace("Read the first file, and the second check", "Read a")
        )
        self.assertEqual(record["status"], "failed")
        self.assertIn(
            "word for word",
            record["step_results"]["git-commit-write-tasks"]["output"]["stderr"],
        )
        record = attempt(split.replace('["T012"]', '["T001"]'))
        self.assertEqual(record["status"], "failed")
        self.assertEqual(
            self.git("ls-remote", str(self.hosted), "refs/heads/main").split()[0],
            published,
        )

        record = attempt(split)
        self.assertEqual(record["status"], "completed", record)
        output = record["step_results"]["git-commit-write-tasks"]["output"]["data"]
        self.assertEqual(output["replacements"], ["T011", "T012"])
        self.assertEqual(
            self.git("ls-remote", str(self.hosted), "refs/heads/main").split()[0],
            self.git("rev-parse", "HEAD"),
        )
        self.assertEqual(
            self.git("show", "--name-only", "--format=", "HEAD"),
            "specs/001-fixture/tasks.md",
        )
        self.assertTrue((self.workspace / "unrelated.txt").is_file())
        result, state = self.flow(
            "advance",
            parent,
            waiting["occurrence_id"],
            "decomposed",
            "--decomposition",
            run,
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        again, _ = self.flow(
            "advance",
            parent,
            waiting["occurrence_id"],
            "decomposed",
            "--decomposition",
            run,
        )
        self.assertNotEqual(again.returncode, 0)
        result, _ = self.flow("bind", parent)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            json.loads((runs / parent / "binding.json").read_text())["tasks"], ["T011"]
        )

    def test_decomposition_publishes_the_split_of_a_structured_plan(self):
        """The split belongs to plan.json, and completion to Git, so an old box in the view changes nothing."""
        feature = "specs/001-fixture"
        folder = self.workspace / feature
        plan_path, view_path = folder / "plan.json", folder / "tasks.md"
        self.env["SPECKIT_DB"] = f"sqlite:///{self.workspace / '.specify/store.db'}"

        def speckit(*args):
            done = subprocess.run(["speckit", *args], cwd=self.workspace, env=self.env, capture_output=True, text=True)
            self.assertEqual(done.returncode, 0, done.stdout + done.stderr)
            return done.stdout

        def commit(message, *paths):
            self.git("add", *paths)
            self.git("commit", "-q", "--no-verify", "-m", message)

        view_path.write_text(with_milestone(TASKS))
        speckit("convert", str(view_path), "--feature", "001-fixture", "--out", str(plan_path))
        view_path.write_text(speckit("render", "tasks", str(plan_path)))
        commit("Plan the fixture in plan.json", feature)
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("a\n")
        commit(
            "Write the first file\n\nSpec-Kit-Step: git-commit-execute\nSpec-Kit-Tasks: T001\n"
            f"Spec-Kit-Feature: {feature}",
            "first/a.txt",
        )
        self.git("push", "-q", "--no-verify", "origin", "main")
        speckit("load", str(plan_path), "--repo", "dzackgarza/fixture", "--sha", self.git("rev-parse", "HEAD"))
        self.assertIn("- [ ] T001", self.git("show", f"HEAD:{feature}/tasks.md"))

        self.commission_for_feature(feature, tasks=())
        result, state = self.flow("start", feature)
        self.assertEqual(result.returncode, 0, result.stderr)
        for verdict in TO_EXECUTE:
            result, state = self.flow("advance", state["run_id"], state["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        parent, runs = state["run_id"], self.workspace / ".specify/workflows/runs"
        result, bound = self.flow("bind", parent)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bound["tasks"], ["T002"])
        (runs / parent / "too-large-T002.md").write_text("T002 did not land after two approaches.\n")
        result, waiting = self.flow("advance", parent, state["occurrence_id"], "task_too_large")
        self.assertEqual(result.returncode, 0, result.stderr)
        result, child = self.flow(
            "start", "--workflow", "decompose", "--parent", parent, "--feature", feature, "--tasks", "T002", "decompose"
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        run = child["run_id"]
        (runs / run / "decomposition.md").write_text(
            "Unit. T002 Write second.txt.\n\nSubtasks:\n"
            "1. T021 from T002: write second.txt.\n2. T022 from T002: read both files.\n"
        )
        for verdict in ("decomposed", "accepted"):
            result, child = self.flow("advance", run, child["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        committed = plan_path.read_text()
        data = json.loads(committed)
        unit, task = data["units"].pop(), data["tasks"].pop()
        first = {**task, "id": "T021", "description": "Write second.txt", "acceptance": "Write the second file"}
        last = {**task, "id": "T022", "description": "Read second.txt", "prerequisites": ["T021"]}
        data["tasks"] += [first, last]
        data["units"] += [{**unit, "id": f"{unit['id']}{letter}", "budget_hours": 1, "task_ids": [name]}
                          for letter, name in (("a", "T021"), ("b", "T022"))]
        split = json.dumps(data, indent=2) + "\n"
        advanced = []

        def attempt(plan, *paths, edit=lambda view: view):
            plan_path.write_text(plan)
            view_path.write_text(edit(speckit("render", "tasks", str(plan_path))))
            self.git("add", *(paths or (f"{feature}/plan.json", f"{feature}/tasks.md")))
            (runs / run / "commit-message.txt").write_text("Split T002 into T021 and T022\n")
            if advanced:
                self.flow("resume", run)
            else:
                advanced.append(self.flow("advance", run, child["occurrence_id"], "written"))
            record = json.loads((runs / run / "state.json").read_text())
            if record["status"] != "completed":
                self.git("reset", "-q", "--hard")
            return record["status"], record["step_results"]["git-commit-write-tasks"]["output"]

        for reason, refused in (
            ("does not change specs/001-fixture/plan.json", attempt(split, f"{feature}/tasks.md")),
            ("is not the output of", attempt(split, edit=lambda view: view.replace("- [ ] T021", "- [x] T021"))),
            ("word for word", attempt(split.replace("Read both files", "Read one file"))),
        ):
            self.assertEqual(refused[0], "failed", refused)
            self.assertIn(reason, refused[1]["stderr"])
        status, output = attempt(split)
        self.assertEqual(status, "completed", output)
        self.assertEqual(output["data"]["replacements"], ["T021", "T022"])
        self.assertEqual(
            self.git("show", "--name-only", "--format=", "HEAD").splitlines(),
            [f"{feature}/plan.json", f"{feature}/tasks.md"],
        )
        self.assertIn("- [x] T001", self.git("show", f"HEAD:{feature}/tasks.md"))
        result, state = self.flow(
            "advance", parent, waiting["occurrence_id"], "decomposed", "--decomposition", run
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        result, bound = self.flow("bind", parent)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(bound["tasks"], ["T021"])
        active = [row for entry in json.loads(speckit("status", "--repo", "dzackgarza/fixture"))
                  for row in entry["active_runs"]]
        self.assertEqual([row["run_id"] for row in active], [bound["workflow_run_id"]])

    def test_completed_empty_decomposition_is_recoverable(self):
        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        parent = state["run_id"]
        runs = self.workspace / ".specify/workflows/runs"
        result, _ = self.flow("bind", parent)
        self.assertEqual(result.returncode, 0, result.stderr)
        binding = (runs / parent / "binding.json").read_text()
        (runs / parent / "too-large-T001.md").write_text(
            "T001 did not land after two approaches.\n"
        )
        result, waiting = self.flow(
            "advance", parent, state["occurrence_id"], "task_too_large"
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        result, child_state = self.flow(
            "start",
            "--workflow",
            "decompose",
            "--parent",
            parent,
            "--feature",
            "specs/001-fixture",
            "--tasks",
            "T001",
            "decompose",
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        old = child_state["run_id"]
        record = json.loads((runs / old / "state.json").read_text())
        record["status"] = "completed"
        record["current_step_id"] = "git-push-write-tasks"
        record["step_results"] = {
            "plan-decomposition": {
                "output": {"choice": "decomposed"},
                "status": "completed",
            },
            "review-decomposition": {
                "output": {"choice": "accepted"},
                "status": "completed",
            },
            "write-tasks": {"output": {"choice": "written"}, "status": "completed"},
            "git-commit-write-tasks": {
                "output": {
                    "exit_code": 0,
                    "stdout": '{"commit": null}\n',
                    "stderr": "",
                    "data": {"commit": None},
                },
                "status": "completed",
            },
            "git-push-write-tasks": {
                "output": {"published": self.git("rev-parse", "HEAD")},
                "status": "completed",
            },
        }
        (runs / old / "state.json").write_text(json.dumps(record))
        refused, _ = self.flow(
            "advance",
            parent,
            waiting["occurrence_id"],
            "decomposed",
            "--decomposition",
            old,
        )
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("--supersede " + old, refused.stderr + refused.stdout)
        result, successor = self.flow(
            "start",
            "--workflow",
            "decompose",
            "--supersede",
            old,
            "--parent",
            parent,
            "--feature",
            "specs/001-fixture",
            "--tasks",
            "T001",
            "decompose",
        )
        self.assertEqual(result.returncode, 0, result.stderr + result.stdout)
        self.assertNotEqual(successor["run_id"], old)
        self.assertIn("plan-decomposition", successor["gate"]["step_id"].split(":"))
        self.assertEqual((runs / parent / "binding.json").read_text(), binding)
        self.assertEqual(
            json.loads((runs / parent / "state.json").read_text())["status"], "paused"
        )

    def studied(self):
        identity = "design:specs/001-fixture:document-commit"
        self.commission(
            "dzackgarza/fixture#1",
            workflow="workflow-design",
            route={
                "kind": "start",
                "workflow": "workflow-design",
                "work_unit": identity,
                "feature": None,
                "tasks": [],
            },
            investigation_identity=identity,
        )
        (self.workspace / ".specify/memory").mkdir()
        (self.workspace / ".specify/memory/constitution.md").write_text(
            "# Constitution\n\n## Core Principles\n\nFixture principle.\n"
        )
        result, state = self.flow("start", "--workflow", "workflow-design", identity)
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        (run / "request.md").write_text("Fixture request\n")

        def advance(state, outcome, notes=""):
            (run / "work.md").write_text(
                f"Occurrence: {state['occurrence_id']}\nOutcome: {outcome}\n\n{notes}Fixture evidence.\n"
            )
            return self.flow(
                "advance", state["run_id"], state["occurrence_id"], outcome
            )

        result, state = advance(state, "framed")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(state["current_step_id"], "observe", state)
        research = self.workspace / "specs/001-fixture/research.md"
        research.write_text("# Research\n\nF1: fixture finding.\n")
        self.git("add", "specs/001-fixture/research.md")
        (run / "commit-message.txt").write_text("Record the fixture findings\n")
        result, state = advance(state, "recorded")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertEqual(state["current_step_id"], "diagnose", state)
        return state, advance

    def test_workflow_design_commits_the_research_that_its_next_step_reads(self):
        self.studied()
        research = self.workspace / "specs/001-fixture/research.md"
        self.assertEqual(
            self.git("show", "HEAD:specs/001-fixture/research.md") + "\n",
            research.read_text(),
        )
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            self.git("rev-parse", "HEAD"),
        )

    def library(self, home):
        """A checkout of the shared workflows, whose programs are those under test."""
        place = home / "ai"
        for name in (
            "docs/workflow-laws.md",
            "opencode/skills/procedure-enforcement/SKILL.md",
            "spec-kit/workflows/disk-repair.yml",
            "spec-kit/workflows/breaches.tsv",
        ):
            (place / name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(REPOSITORY / name, place / name)

        def git(*arguments, **dates):
            subprocess.run(["git", "-c", "core.hooksPath=/dev/null", *arguments], cwd=place, env={**self.env, **dates}, check=True)

        git("init", "-q", "-b", "main")
        git("remote", "add", "origin", "https://github.com/dzackgarza/shared-workflows.git")
        git("add", ".")
        git("commit", "-qm", "fixture", GIT_COMMITTER_DATE="2026-01-01T00:00:00Z")
        (place / "spec-kit/workflows/formal").symlink_to(REPOSITORY / "spec-kit/workflows/formal")
        return place

    def test_a_workflow_definition_is_accepted_only_by_a_filed_review_of_its_installed_text(self):
        home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="d-")))
        self.env["HOME"] = str(home)
        library = self.library(home)
        register = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="c-"))) / "c"
        self.env.update(clerk_fixture.establish(register))
        state, advance = self.studied()
        run = state["run_id"]

        def reach(outcome, step):
            nonlocal state
            result, state = advance(state, outcome)
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn(step, state["gate"]["step_id"].split(":"), state)

        (self.workspace / "specs/001-fixture/spec.md").write_text("# Objective\n\nOne reader finds a finding.\n")
        self.git("add", "specs/001-fixture/spec.md")
        self.git("-c", "core.hooksPath=/dev/null", "commit", "-qm", "State the objective")
        reach("compared", "plan")
        (self.workspace / "specs/001-fixture/plan.md").write_text("The plan answers F1.\n")
        self.git("add", "specs/001-fixture/plan.md")
        (self.workspace / ".specify/workflows/runs" / run / "commit-message.txt").write_text("Record the fixture plan\n")
        (self.workspace / ".specify/workflows/runs" / run / "work.md").write_text("")
        result, state = advance(
            state,
            "reuse",
            "Finding: F1\nWorkflow: disk-repair\nDecision: attribute\nShortcut: Name a process without looking.\n"
            "Refused by: compiler-before\nNot done: none\nStandard: Process accounting of the operating system.\n",
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        reach("bound", "evaluate")
        refused, _ = advance(state, "complete")
        self.assertIn("The register has no review of the present documents", refused.stderr)
        clerk_fixture.published(register, library)
        requirement = {"requirement": "The four questions", "source": "standard.md", "status": "met", "path": "after.yml"}
        clerk_fixture.answer(register, answer={"verdict": "aligned", "findings": [], "requirements": [requirement]})
        filed = clerk_fixture.flow(register, self.workspace, self.env, "review", run)
        self.assertEqual(filed.returncode, 0, filed.stderr)
        subject = clerk_fixture.entries(register)[0]["subject"]
        self.assertEqual((subject["phase"], subject["repository"]), ("definition", "dzackgarza/shared-workflows"))
        self.assertEqual(set(subject["files"]), {"before.yml", "after.yml", "standard.md", "breaches.tsv", "design.json"})
        definition = library / "spec-kit/workflows/disk-repair.yml"
        reviewed = definition.read_text()
        definition.write_text(reviewed + "\n")
        refused, _ = advance(state, "complete")
        self.assertIn("The register has no review of the present documents", refused.stderr)
        definition.write_text(reviewed)
        accepted, state = advance(state, "complete")
        self.assertEqual(accepted.returncode, 0, accepted.stdout + accepted.stderr)
        self.assertEqual(state["status"], "completed", state)

        def publish():
            return clerk_fixture.flow(register, self.workspace, self.env, "publish-review", run)

        definition.write_text(reviewed + "\n")
        self.assertIn("The register has no accepted review of the present definition", publish().stderr)
        definition.write_text(reviewed)
        published = publish()
        page = library / "spec-kit/workflows/definition-reviews/disk-repair.json"
        self.assertEqual((published.returncode, published.stdout.strip()), (0, str(page)), published.stderr)
        signed = page.read_text()

        def listed():
            return subprocess.run(
                [str(clerk_fixture.BINARY), "judged", str(page.parent), definition.name, str(definition)],
                env={**self.env, "CLERK_FIXTURE": str(register)}, capture_output=True, text=True, timeout=120,
            )

        number = clerk_fixture.entries(register)[0]["number"]
        self.assertEqual(listed().stdout, f"workflow\treview\ndisk-repair\t{number}\n", listed().stderr)
        definition.write_text(reviewed + "\n")
        self.assertEqual(listed().stdout, "workflow\treview\n", listed().stderr)
        definition.write_text(reviewed)
        for changed in (signed.replace(subject["files"]["after.yml"], "0" * 64), "[]\n"):
            page.with_name("another.json").write_text(changed)
            for refused in (publish(), listed()):
                self.assertIn("another.json", refused.stderr)
                self.assertNotEqual(refused.returncode, 0)


if __name__ == "__main__":
    unittest.main()
