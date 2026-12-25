import json
import re
import subprocess
import unittest

from task_fixture import NEXT_UNIT_REFUSAL, TaskFixture, task_document, with_milestone


class ReturnedUnitTest(TaskFixture):
    def test_grouped_returned_work(self):
        feature = "specs/004-returned"
        run = self.native_run(feature)
        path = self.workspace / feature / "tasks.md"
        addition = (
            task_document(
                2,
                [
                    ("T001", " ", "first/**", ["T000"], "Write file", "Read file"),
                    ("T002", " ", "first/**", ["T001"], "Use file", "Verify content"),
                ],
            )
            .split("### Unit 1: T001", 1)[1]
            .replace("### Unit 2: T002\nPaths: first/**\n", "")
        )
        path.write_text(
            path.read_text().split("<!-- itree-task-document:v1:end")[0]
            + "### Unit 3: T001, T002"
            + addition.replace("order = 0", "order = 2").replace(
                "order = 1", "order = 3"
            )
        )
        self.commission_for_feature(feature, tasks=("T001", "T002"))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(unit["tasks"], ["T001", "T002"], result.stderr)
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.land(run, feature, "T002", "executed")
        self.assertIn(
            "Spec-Kit-Tasks: T001, T002", self.git("show", "-s", "--format=%B", "HEAD")
        )

    def test_task_scoped_commission_binds_returned_unit(self):
        feature = "specs/004-returned"
        run = self.native_run(feature, task_ids="T000")
        path = self.workspace / feature / "tasks.md"
        addition = task_document(
            2, [("T001", " ", "first/**", ["T000"], "Write file", "Read file")]
        ).split("### Unit 1: T001", 1)[1]
        path.write_text(
            path.read_text().split("<!-- itree-task-document:v1:end")[0]
            + "### Unit 3: T001"
            + addition.replace("order = 0", "order = 2")
        )
        self.commission_for_feature(feature, tasks=("T000b",))
        refused, _ = self.flow("bind", run.name)
        self.assertEqual(refused.returncode, 1, refused.stdout)
        self.assertIn("no matching valid commission", refused.stderr)
        self.commission_for_feature(feature, tasks=("T000",))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001"])
        self.assertIn("returned", unit)

    def insert_unit(self, path, task, number, before):
        text = path.read_text()
        at = text.index(f"### Unit 2: {before}")
        order = int(re.search(rf'id = "{before}"\n    order = (\d+)', text)[1])
        addition = (
            task_document(
                202, [(task, " ", "ahead/**", ["T000"], f"Correct by {task}", "Read it")]
            )
            .split("<!-- itree-task-document:v1:start -->\n", 1)[1]
            .split("<!-- itree-task-document:v1:end", 1)[0]
            .replace(f"### Unit 1: {task}", f"### Unit {number}: {task}")
            .replace("order = 0", f"order = {order}")
        )
        later = re.sub(
            r"(?m)^    order = (\d+)$",
            lambda match: f"    order = {int(match[1]) + 1}",
            text[at:],
        )
        path.write_text(text[:at] + addition + later)

    def reach_execute_after(self, run, verdicts):
        for verdict in verdicts:
            result, state = self.flow("next", run.name)
            self.assertEqual(result.returncode, 0, result.stderr)
            result, state = self.flow(
                "advance", run.name, state["occurrence_id"], verdict
            )
            self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)

    def test_review_return_binds_under_commissioned_scope_of_issue_run(self):
        feature = "specs/012-returned-commissioned"
        issue = "dzackgarza/fixture#202"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T000", " ", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        run, bound, unit = self.issue_run(feature, issue, ("T000",))
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.assertEqual(unit["tasks"], ["T000"])
        self.land(run, feature, "T000", "executed")
        self.reach_execute_after(run, ["converged", "tasks_appended"])
        next_unit = NEXT_UNIT_REFUSAL.format(issue=issue)
        self.assertRegex(self.refused_bind(run), next_unit)
        self.insert_unit(path, "T010", 3, "T009")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T010"])
        self.assertIn("returned", unit)
        self.land(run, feature, "T010", "executed")
        self.assertIn(
            "Spec-Kit-Tasks: T010", self.git("show", "-s", "--format=%B", "HEAD")
        )
        self.reach_execute_after(run, ["tasks_appended"])
        self.assertRegex(self.refused_bind(run), next_unit)
        self.insert_unit(path, "T011", 4, "T009")
        self.assertRegex(self.refused_bind(run), next_unit)

    def returned_exact_assignment(self, results):
        feature = "specs/024-exact-review-return"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T001", " ", "first/**", [], "Write first.txt", "Read first.txt"),
                ("T002", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        run = self.native_run(
            feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001"
        )
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.land(run, feature, "T001", "executed")
        self.reach_execute_after(run, results)
        return run, path

    def assert_return_without_change_finishes(self, run, path):
        landed = (run / "units.jsonl").read_text()
        result, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        results = json.loads((run / "state.json").read_text())["step_results"]
        printed = results["git-commit-execute"]["output"]["stdout"].strip().splitlines()[-1]
        self.assertEqual(json.loads(printed), {"commit": None})
        self.assertEqual((run / "units.jsonl").read_text(), landed)
        self.assertIn("- [ ] T002 ", path.read_text())
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)

    def test_review_return_finishes_an_exact_assignment(self):
        run, path = self.returned_exact_assignment(["converged", "tasks_appended"])
        self.assert_return_without_change_finishes(run, path)

    def test_converge_return_finishes_an_exact_assignment(self):
        run, path = self.returned_exact_assignment(["tasks_appended"])
        self.assert_return_without_change_finishes(run, path)

    def test_correction_after_an_exact_assignment_names_the_returned_unit(self):
        run, _ = self.returned_exact_assignment(["tasks_appended"])
        self.assertIn("returned unit", self.refused_bind(run))
        (self.workspace / "first").mkdir()
        (self.workspace / "first/fix.txt").write_text("correction\n")
        self.git("add", "first/fix.txt")
        (run / "commit-paths.txt").write_text("first/fix.txt\n")
        (run / "commit-message.txt").write_text("Correct T001\n")
        result, state = self.flow("next", run.name)
        result, _ = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("returned unit", result.stderr)
        self.assertIn(f"speckit-flow bind {run.name}", result.stderr)

    def test_insertion_while_a_commissioned_task_is_unchecked_stays_refused(self):
        feature = "specs/013-unreturned-commissioned"
        issue = "dzackgarza/fixture#202"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T000", " ", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T001", " ", "first/**", [], "Write first.txt", "Read first.txt"),
                ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        run, bound, unit = self.issue_run(feature, issue, ("T000", "T001"))
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.assertEqual(unit["tasks"], ["T000"])
        self.land(run, feature, "T000", "task_done")
        self.insert_unit(path, "T010", 4, "T001")
        refusal = NEXT_UNIT_REFUSAL.format(issue=issue)
        self.assertRegex(self.refused_bind(run), refusal)

    def returned_beside_another_commission(self, feature, assigned, others):
        issue = "dzackgarza/fixture#202"
        other = "dzackgarza/fixture#203"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T000", " ", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        self.investigations_in_order(later=issue, earlier=other)
        run, bound, unit = self.issue_run(feature, issue, assigned)
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.assertEqual(unit["tasks"], ["T000"])
        for task in assigned[1:]:
            self.land(run, feature, "T000", "task_done")
            bound, _ = self.flow("bind", run.name)
            self.assertEqual(bound.returncode, 0, bound.stderr)
        self.land(run, feature, assigned[-1], "executed")
        self.reach_execute_after(run, ["converged", "tasks_appended"])
        self.commission(
            issue, feature=feature, tasks=others, investigation_identity=other
        )
        return run, path

    def test_another_commission_does_not_block_a_returned_unit(self):
        run, path = self.returned_beside_another_commission(
            "specs/015-second-commission-blocks", ("T000",), ("T000", "T009")
        )
        self.insert_unit(path, "T010", 3, "T009")
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T010"])
        self.assertEqual(unit["derived_scope"], ["T000"])

    def test_another_commission_does_not_admit_a_returned_unit(self):
        run, path = self.returned_beside_another_commission(
            "specs/016-second-commission-admits", ("T000", "T009"), ("T000",)
        )
        path.write_text(path.read_text().replace("- [x] T009", "- [ ] T009"))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-qm", "Open T009 again", "--", str(path))
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.insert_unit(path, "T010", 3, "T009")
        self.assertRegex(
            self.refused_bind(run),
            NEXT_UNIT_REFUSAL.format(issue="dzackgarza/fixture#202"),
        )

    def test_return_of_another_run_admits_no_insertion(self):
        feature = "specs/014-return-of-another-run"
        issue = "dzackgarza/fixture#202"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T000", " ", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        run, bound, unit = self.issue_run(feature, issue, ("T000",))
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.land(run, feature, "T000", "executed")
        self.reach_execute_after(run, ["converged", "tasks_appended"])
        self.insert_unit(path, "T010", 3, "T009")
        second, bound, _ = self.issue_run(feature, issue, ("T000",))
        self.assertEqual(bound.returncode, 1, bound.stdout)
        self.assertRegex(bound.stderr, NEXT_UNIT_REFUSAL.format(issue=issue))
        self.assertFalse((second / "binding.json").exists())

    def test_returned_unit_precedes_unfinished_units(self):
        feature = "specs/011-returned-ahead"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            task_document(
                11,
                [
                    ("T000", "x", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                    ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
                ],
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan the returned-ahead feature")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(
            feature,
            work_unit=f"{feature}:T000",
            feature_directory=feature,
            task_ids="T000",
        )
        returned = (
            task_document(
                11, [("T010", " ", "ahead/**", ["T000"], "Correct ahead.txt", "Read it")]
            )
            .split("<!-- itree-task-document:v1:start -->\n", 1)[1]
            .split("<!-- itree-task-document:v1:end", 1)[0]
            .replace("### Unit 1: T010", "### Unit 3: T010")
            .replace("order = 0", "order = 1")
        )
        later = path.read_text().index("### Unit 2: T009")
        text = path.read_text()
        path.write_text(
            text[:later] + returned + text[later:].replace("order = 1", "order = 2")
        )
        self.commission_for_feature(feature, tasks=("T000",))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T010"])
        self.land(run, feature, "T010", "executed")
        self.assertIn(
            "Spec-Kit-Tasks: T010", self.git("show", "-s", "--format=%B", "HEAD")
        )
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "converged")
        self.assertEqual(result.returncode, 0, result.stderr)

    def planner_commit(self, message, changes):
        planner = self.workspace.parent / "planner"
        if planner.exists():
            subprocess.run(
                ["git", "pull", "-q", "--ff-only", "origin", "main"],
                cwd=planner,
                env=self.env,
                check=True,
            )
        else:
            subprocess.run(
                ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", str(planner)],
                env=self.env,
                check=True,
            )
        for name, change in changes.items():
            target = planner / name
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_text(change(target.read_text() if target.exists() else ""))
        for command in (
            ["add", "-A"],
            ["-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", message],
            ["-c", "core.hooksPath=/dev/null", "push", "-q", "origin", "main"],
        ):
            subprocess.run(["git", *command], cwd=planner, env=self.env, check=True)
        revision = subprocess.run(
            ["git", "rev-parse", "HEAD"],
            cwd=planner,
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()
        self.git("pull", "-q", "--ff-only", "origin", "main")
        return revision

    def bound_returned_unit(self, feature):
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            task_document(
                202,
                [
                    ("T000", "x", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                    ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
                ],
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", f"Plan {feature}")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(
            feature,
            work_unit=f"{feature}:T000",
            feature_directory=feature,
            task_ids="T000",
        )
        planned = path.read_text()
        path.write_text(self.returned_unit_text(planned))
        self.commission_for_feature(feature, tasks=("T000",))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T010"])
        path.write_text(planned)
        return run, unit

    def returned_unit_text(self, text):
        returned = (
            task_document(
                202, [("T010", " ", "ahead/**", ["T000"], "Correct ahead.txt", "Read it")]
            )
            .split("<!-- itree-task-document:v1:start -->\n", 1)[1]
            .split("<!-- itree-task-document:v1:end", 1)[0]
            .replace("### Unit 1: T010", "### Unit 3: T010")
            .replace("order = 0", "order = 1")
        )
        later = text.index("### Unit 2: T009")
        return text[:later] + returned + text[later:].replace("order = 1", "order = 2")

    def release(self, run, verdict, revision, authority):
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        return self.flow(
            "advance",
            run.name,
            state["occurrence_id"],
            verdict,
            "--plan-revision",
            revision,
            "--authority",
            authority,
        )

    def released_events(self, run):
        return [
            json.loads(line)
            for line in (run / "log.jsonl").read_text().splitlines()
            if '"unit_released"' in line
        ]

    def converge_to_review(self, run):
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        result, state = self.flow(
            "advance", run.name, state["occurrence_id"], "converged"
        )
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        print(result.stdout)
        self.assertIn("audit-contribution", state["gate"]["step_id"].split(":"), state)

    def test_planning_revision_releases_a_bound_unit_the_planner_replaced(self):
        feature = "specs/020-replaced-unit"
        authority = "https://github.com/dzackgarza/fixture/issues/202#issuecomment-1"
        run, unit = self.bound_returned_unit(feature)
        revision = self.planner_commit(
            f"Replace unit {unit['unit']} of {feature}",
            {
                f"{feature}/tasks.md": lambda text: self.returned_unit_text(text).replace(
                    "### Unit 3: T010", "### Unit 4: T010"
                ),
            },
        )
        result, state = self.release(run, "executed", revision, authority)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        events = self.released_events(run)
        self.assertEqual(len(events), 1, events)
        print(json.dumps(events[0], sort_keys=True))
        self.assertEqual(
            {key: events[0].get(key) for key in ("step_id", "unit", "tasks", "plan_revision", "authority")},
            {
                "step_id": "execute",
                "unit": unit["unit"],
                "tasks": ["T010"],
                "plan_revision": revision,
                "authority": authority,
            },
        )
        self.assertIn("timestamp", events[0])
        for name in ("binding.json", "commit-paths.txt", "commit-message.txt"):
            self.assertFalse((run / name).exists(), name)
        self.assertFalse((run / "units.jsonl").exists())
        results = json.loads((run / "state.json").read_text())["step_results"]
        printed = results["git-commit-execute"]["output"]["stdout"].strip().splitlines()[-1]
        self.assertEqual(json.loads(printed), {"commit": None, "plan_revision": revision})
        self.assertEqual(self.git("rev-parse", "HEAD"), revision)
        self.assertIn(
            "- [ ] T010 ", (self.workspace / feature / "tasks.md").read_text()
        )
        self.assertEqual(
            self.git("ls-remote", "origin", "refs/heads/main").split()[0],
            self.git("rev-parse", "HEAD"),
        )
        self.converge_to_review(run)

    def test_refused_commit_of_a_corrected_record_is_released(self):
        feature = "specs/023-corrected-at-commit"
        authority = "https://github.com/dzackgarza/fixture/issues/210#issuecomment-2"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T001", " ", "first/**", [], "Write first.txt", "Read first.txt"),
                ("T002", " ", "later/**", ["T001"], "Write later.txt", "Read later.txt"),
            ],
        )
        run = self.native_run(
            feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001"
        )
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        revision = self.planner_commit(
            f"Correct the paths of T001 in {feature}",
            {f"{feature}/tasks.md": lambda text: text.replace("first/**", "first/**, extra/**", 1)},
        )
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", str(path))
        (run / "commit-message.txt").write_text("Land T001\n")
        (run / "commit-paths.txt").write_text("")
        result, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 1, state)
        self.assertEqual(state["current_step_id"], "git-commit-execute", state)
        self.assertIn("no longer ready", (run / "state.json").read_text())
        self.git("checkout", "-q", "HEAD", "--", str(path))
        result, state = self.flow(
            "resume", run.name, "--plan-revision", revision, "--authority", authority
        )
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.assertEqual(len(self.released_events(run)), 1)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        result, state = self.flow(
            "advance", run.name, state["occurrence_id"], "tasks_appended"
        )
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["paths"], ["first/**", "extra/**"])

    def test_planning_revision_rebinds_a_corrected_record(self):
        feature = "specs/022-corrected-record"
        authority = "https://github.com/dzackgarza/fixture/issues/210#issuecomment-1"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            with_milestone(
                task_document(
                    210,
                    [
                        ("T001", " ", "first/**", [], "Write first.txt", "Read first.txt"),
                        ("T002", " ", "later/**", ["T001"], "Write later.txt", "Read later.txt"),
                    ],
                ),
                "1h",
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", f"Plan {feature}")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(
            feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001"
        )
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        binding = json.loads((run / "binding.json").read_text())
        binding["budget"]["bound_at"] -= 2 * 3600
        (run / "binding.json").write_text(json.dumps(binding) + "\n")
        unchanged = self.planner_commit(
            f"Note the plan of {feature}",
            {f"{feature}/plan.md": lambda text: text + "A note.\n"},
        )
        with self.subTest("an unchanged record is not released"):
            result, state = self.release(run, "task_done", unchanged, authority)
            self.assertNotEqual(result.returncode, 0, result.stdout)
            self.assertIn("The planner has not replaced it.", result.stderr)
            self.assertTrue((run / "binding.json").exists())
        revision = self.planner_commit(
            f"Correct the record of unit {unit['unit']} of {feature}",
            {
                f"{feature}/tasks.md": lambda text: text.replace(
                    "Paths: first/**\nBudget: 1h", "Paths: first/**, extra/**\nBudget: 3h", 1
                ),
            },
        )
        result, state = self.release(run, "task_done", revision, authority)
        with self.subTest("a corrected record of the same tasks is released"):
            self.assertEqual(result.returncode, 0, (result.stderr, state))
            events = self.released_events(run)
            self.assertEqual(len(events), 1, events)
            self.assertEqual(events[0]["tasks"], ["T001"])
            self.assertEqual(events[0]["plan_revision"], revision)
            self.assertAlmostEqual(events[0]["used_hours"], 2.0, delta=0.1)
            self.assertFalse((run / "binding.json").exists())
            self.assertIn("- [ ] T001 ", path.read_text())
        result, rebound = self.flow("bind", run.name)
        with self.subTest("the corrected record is bound again with the earlier hours"):
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(rebound["tasks"], ["T001"])
            self.assertEqual(rebound["paths"], ["first/**", "extra/**"])
            self.assertEqual(rebound["budget"]["hours"], 3.0)
            self.assertAlmostEqual(rebound["budget"]["earlier_hours"], 2.0, delta=0.1)
            result, state = self.flow("next", run.name)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertNotIn("over_budget", state)
        binding = json.loads((run / "binding.json").read_text())
        binding["budget"]["bound_at"] -= 1.5 * 3600
        (run / "binding.json").write_text(json.dumps(binding) + "\n")
        result, state = self.flow("next", run.name)
        with self.subTest("the earlier hours count against the corrected budget"):
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(state["over_budget"]["hours_since_binding"], 1.5)
            self.assertAlmostEqual(state["over_budget"]["earlier_hours"], 2.0, delta=0.1)
            self.assertEqual(state["over_budget"]["budget_hours"], 3.0)
            self.assertEqual(state["over_budget"]["result"], "task_too_large")

    def test_planning_revision_after_a_review_without_a_binding(self):
        feature = "specs/021-revised-after-review"
        issue = "dzackgarza/fixture#202"
        authority = "https://github.com/dzackgarza/fixture/issues/202#issuecomment-2"
        self.plan_unscoped_feature(
            feature,
            [
                ("T000", " ", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", " ", "later/**", [], "Write later.txt", "Read later.txt"),
            ],
        )
        run, bound, unit = self.issue_run(feature, issue, ("T000",))
        self.assertEqual(bound.returncode, 0, bound.stderr)
        self.land(run, feature, "T000", "executed")
        self.reach_execute_after(run, ["converged", "tasks_appended"])
        self.assertFalse((run / "binding.json").exists())
        landed = (run / "units.jsonl").read_text()
        revision = self.planner_commit(
            f"Correct the plan of {feature}",
            {
                f"{feature}/tasks.md": lambda text: text.replace(
                    '"Write later.txt"', '"Write later.txt and its index"'
                ),
            },
        )
        result, state = self.release(run, "executed", revision, authority)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        events = self.released_events(run)
        self.assertEqual(len(events), 1, events)
        print(json.dumps(events[0], sort_keys=True))
        self.assertEqual(
            {key: events[0].get(key) for key in ("unit", "tasks", "plan_revision", "authority")},
            {"unit": "", "tasks": [], "plan_revision": revision, "authority": authority},
        )
        self.assertEqual((run / "units.jsonl").read_text(), landed)
        self.assertEqual(self.git("rev-parse", "HEAD"), revision)
        self.converge_to_review(run)

    def test_planning_revision_refusals(self):
        feature = "specs/022-revision-refusals"
        authority = "https://github.com/dzackgarza/fixture/issues/202#issuecomment-3"
        run, unit = self.bound_returned_unit(feature)
        base = json.loads((run / "binding.json").read_text())["base_sha"]
        outside = self.planner_commit(
            "Move a file outside the plan", {"notes/outside.txt": lambda text: "outside\n"}
        )
        own = self.planner_commit(
            f"Correct the plan of {feature}\n\nSpec-Kit-Run: {run.name}",
            {f"{feature}/plan.md": lambda text: "own run\n"},
        )
        revision = self.planner_commit(
            f"Land the returned unit of {feature}",
            {f"{feature}/tasks.md": self.returned_unit_text},
        )
        stray = self.git("commit-tree", "HEAD^{tree}", "-p", "HEAD", "-m", "Not on main")
        tasks = self.workspace / feature / "tasks.md"

        def refused(fact, revision, authority=authority, verdict="executed"):
            result, state = self.release(run, verdict, revision, authority)
            self.assertNotEqual(result.returncode, 0, (fact, result.stdout))
            self.assertIn(fact, result.stderr)
            self.assertTrue((run / "binding.json").exists(), fact)
            self.assertEqual(self.released_events(run), [], fact)

        refused("is not 40 hexadecimal digits", "abc123")
        refused("is not on the history of HEAD", stray)
        refused("does not descend from the base", base)
        refused("changes no planning file under specs/", outside)
        refused("is a commit of this run", own)
        planned = tasks.read_text()
        tasks.write_text(planned + "\n")
        refused(f"still lists unit {unit['unit']} with its tasks", revision)
        tasks.write_text(planned)
        refused(f"still lists unit {unit['unit']} with its tasks", revision)
        refused("authority is empty", revision, authority="")
        refused(
            "Only the await-plan and execute gates take a planning revision",
            revision,
            verdict="reject",
        )
        result, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertNotEqual(result.returncode, 0, result.stdout)
        result, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        result, state = self.flow("next", run.name)
        self.assertNotIn(
            "converge", ((state or {}).get("gate") or {}).get("step_id", "").split(":"), state
        )

        other = "specs/023-unbound-revision"
        path = self.workspace / other / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            task_document(
                203, [("T001", " ", "first/**", [], "Write first.txt", "Read first.txt")]
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", f"Plan {other}")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        unbound = self.native_run(
            other, work_unit=f"{other}:T001", feature_directory=other, task_ids="T001"
        )
        corrected = self.planner_commit(
            f"Correct the plan of {other}",
            {f"{other}/tasks.md": lambda text: text.replace('"Write first.txt"', '"Write first.txt again"')},
        )
        result, state = self.release(unbound, "executed", corrected, authority)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn(f"speckit-flow bind {unbound.name}", result.stderr)
        result, bound = self.flow("bind", unbound.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.land(unbound, other, "T001", "executed")
        result, state = self.flow("next", unbound.name)
        self.assertIn("converge", state["gate"]["step_id"].split(":"), state)
        result, state = self.release(unbound, "converged", corrected, authority)
        self.assertNotEqual(result.returncode, 0, result.stdout)
        self.assertIn("Only the await-plan and execute gates take a planning revision", result.stderr)

    def test_a_changed_plan_of_a_bound_unit_names_its_release(self):
        feature = "specs/024-changed-paths"
        tasks = self.plan_unscoped_feature(
            feature, [("T001", " ", "first/**", [], "Write first.txt", "Read first.txt")]
        )
        run = self.native_run(
            feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001"
        )
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        revision = self.planner_commit(
            f"Correct the paths of {feature}",
            {
                f"{feature}/tasks.md": lambda text: text.replace(
                    "Paths: first/**", "Paths: first/**, extra/**"
                )
            },
        )
        named = f"speckit-flow advance {run.name} OCCURRENCE task_done --plan-revision SHA"

        def refused(facts, attempt):
            result, _ = attempt
            self.assertNotEqual(result.returncode, 0, result.stdout)
            for fact in facts:
                self.assertIn(fact, result.stderr)
            self.assertTrue((run / "binding.json").exists(), facts)

        refused(["binding is open", "Release the unit", named], self.flow("bind", run.name))
        (self.workspace / "first").mkdir()
        (self.workspace / "first/staged.txt").write_text("staged\n")
        self.git("add", "first/staged.txt")
        authority = "https://github.com/dzackgarza/fixture/issues/202#issuecomment-4"
        refused(
            ["staged change to a path of the bound unit", "Restore", named],
            self.release(run, "task_done", revision, authority),
        )
        self.git("rm", "-q", "--cached", "first/staged.txt")
        planned = tasks.read_text()
        tasks.write_text(planned + "\n")
        refused(
            ["tasks.md differs from HEAD", "Restore", named],
            self.release(run, "task_done", revision, authority),
        )
        tasks.write_text(planned)
        result, _ = self.release(run, "task_done", revision, authority)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertFalse((run / "binding.json").exists())


if __name__ == "__main__":
    unittest.main()
