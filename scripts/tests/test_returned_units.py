import json
import unittest

from task_fixture import NEXT_UNIT_REFUSAL, TaskFixture, delivery, insert_tasks, task_document, write_commit


class ReturnedUnitTest(TaskFixture):
    def review_return(self, feature, **scope):
        run = self.native_run(feature, **scope)
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T000"])
        self.land(run, feature, "T000", "executed")
        self.reach_execute_after(run, ["converged", "tasks_appended"])
        return run

    def test_grouped_returned_work(self):
        feature = "specs/004-returned"
        run = self.review_return(feature)
        path = self.workspace / feature / "plan.json"
        path.write_text(insert_tasks(path.read_text(), 3, [
            ("T001", "first/**", ["T000"], "Write file", "Read file"),
            ("T002", "first/**", ["T001"], "Use file", "Verify content"),
        ]))
        result, unit = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(unit["tasks"], ["T001", "T002"], result.stderr)
        self.land(run, feature, "T002", "executed")
        self.assertIn(
            "Spec-Kit-Tasks: T001, T002", self.git("show", "-s", "--format=%B", "HEAD")
        )

    def test_task_scoped_commission_binds_returned_unit(self):
        feature = "specs/004-returned"
        run = self.review_return(feature, task_ids="T000")
        path = self.workspace / feature / "plan.json"
        path.write_text(insert_tasks(path.read_text(), 3, [
            ("T001", "first/**", ["T000"], "Write file", "Read file")
        ]))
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
        path.write_text(insert_tasks(path.read_text(), number, [
            (task, "ahead/**", ["T000"], f"Correct by {task}", "Read it")
        ], before=before))

    def test_review_return_binds_under_commissioned_scope_of_issue_run(self):
        feature = "specs/012-returned-commissioned"
        issue = "dzackgarza/fixture#202"
        path = self.plan_unscoped_feature(
            feature,
            [
                ("T000", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", "later/**", [], "Write later.txt", "Read later.txt"),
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
                ("T001", "first/**", [], "Write first.txt", "Read first.txt"),
                ("T002", "later/**", [], "Write later.txt", "Read later.txt"),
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
        self.assertIn("T002", self.ready_tasks(str(path.parent.relative_to(self.workspace))))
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
        write_commit(run, "Correct T001", ["first/fix.txt"])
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
                ("T000", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T001", "first/**", [], "Write first.txt", "Read first.txt"),
                ("T009", "later/**", [], "Write later.txt", "Read later.txt"),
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
                ("T000", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", "later/**", [], "Write later.txt", "Read later.txt"),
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
        delivered = self.git("rev-parse", "HEAD")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "--allow-empty", "-qm", f"Open T009 again\n\nSpec-Kit-Reverts: {delivered}")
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
                ("T000", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                ("T009", "later/**", [], "Write later.txt", "Read later.txt"),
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
        path = self.workspace / feature / "plan.json"
        path.parent.mkdir()
        path.write_text(
            task_document(
                11,
                [
                    ("T000", "ahead/**", [], "Write ahead.txt", "Read ahead.txt"),
                    ("T009", "later/**", [], "Write later.txt", "Read later.txt"),
                ],
                feature=feature,
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan the returned-ahead feature")
        self.git("commit", "--allow-empty", "-qm", delivery(feature, "1", ["T000"]))
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        run = self.native_run(
            feature,
            work_unit=f"{feature}:T000",
            feature_directory=feature,
            task_ids="T000",
        )
        self.insert_unit(path, "T010", 3, "T009")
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


if __name__ == "__main__":
    unittest.main()
