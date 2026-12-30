import json
from pathlib import Path
import subprocess
import tempfile
import unittest

from test_task_bound_commits import REPOSITORY, task_document, with_milestone


class PlanCheckpointTest(unittest.TestCase):
    """Feed the actual checkpoint reader into the native readiness decision."""

    def setUp(self):
        workspace = tempfile.TemporaryDirectory()
        self.addCleanup(workspace.cleanup)
        self.root = Path(workspace.name)
        subprocess.run(["git", "init", "-q", self.root], check=True)
        self.flow = REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow"
        self.path = "specs/010-budget/tasks.md"
        self.file = self.root / self.path
        self.file.parent.mkdir(parents=True)
        self.ledger = with_milestone(task_document(41, [
            ("T001", "x", "parse.py", [], "Read a receipt", "refuse an empty receipt"),
            ("T002", " ", "total.py", ["T001"], "Add the amounts", "total agrees to the cent"),
        ]))

    def read(self, revision="worktree"):
        stage = subprocess.run(
            [self.flow, "stage", "read", "task-documents"], cwd=self.root,
            input=json.dumps({"revision": revision, "wanted": self.path}),
            capture_output=True, text=True,
        )
        self.assertEqual(stage.returncode, 0, stage.stderr)
        return subprocess.run(
            [self.flow, "tasks"], cwd=self.root, capture_output=True, text=True,
            input=json.dumps({"target": self.path, "documents": json.loads(stage.stdout),
                              "output": str(self.root / "dependencies.dot")}),
        )

    def assert_next(self, revision="worktree"):
        result = self.read(revision)
        self.assertEqual(result.returncode, 0, result.stderr)
        offered = json.loads(result.stdout)["ready"]
        self.assertEqual([entry["tasks"] for entry in offered], [["T002"]])
        self.assertEqual(offered[0]["paths"], ["total.py"])

    def test_pre_migration_checkpoint_retains_the_completed_provider(self):
        self.file.write_text(self.ledger)
        self.assert_next()

    def test_migrated_checkpoint_keeps_only_the_original_resolution(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import parse_plan_dict
        from speckit_structured.render import render_tasks_markdown

        def git(*args):
            return subprocess.check_output(
                ["git", "-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid", *args],
                cwd=self.root, text=True,
            ).strip()

        git("config", "core.hooksPath", ".git/hooks")
        git("commit", "-qm", "Published provider", "--allow-empty")
        sha = git("rev-parse", "HEAD")
        receipt = {"resolved": [{"kind": "commit", "repository": "dzackgarza/fixture", "sha": sha,
                                 "url": f"https://github.com/dzackgarza/fixture/commit/{sha}"}]}
        source = self.ledger.replace('{"pending":"service exercise"}', json.dumps(receipt), 1)
        self.file.write_text(source)
        git("add", "specs")
        git("commit", "-qm", "Record acceptance")
        other = git("rev-parse", "HEAD")
        data, states = convert_itree_tasks_md(source, self.file.parent.name)
        self.file.with_name("plan.json").write_text(json.dumps(data))
        plan = parse_plan_dict(data)
        view = render_tasks_markdown(plan, states)
        self.assertIn("evidence = " + json.dumps(receipt), view)
        self.file.write_text(view)
        self.assert_next()
        git("add", "specs")
        git("commit", "-qm", "Move to plan.json")
        self.assert_next("HEAD")

        self.file.write_text(view.replace(sha, other))
        self.assertNotEqual(self.read().returncode, 0)
        data["tasks"][0]["acceptance"] = "Different claim"
        self.file.with_name("plan.json").write_text(json.dumps(data))
        self.file.write_text(render_tasks_markdown(parse_plan_dict(data), states))
        self.assertNotEqual(self.read().returncode, 0)
        states["T001"]["status"] = "open"
        self.assertNotIn(sha, render_tasks_markdown(plan, states))

    def test_import_preserves_the_stated_limit_on_a_single_task(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import PlanSchemaError

        source = self.ledger.replace("Budget: 2h", "Budget: 2h\nToken budget: 14571", 1)
        data, _ = convert_itree_tasks_md(source, self.file.parent.name)
        self.assertEqual(data["tasks"][0]["token_budget"], 14571)
        self.assertNotIn("token_budget", data["tasks"][1])
        self.assertEqual(data["tasks"][0]["description"], "Read a receipt")
        with self.assertRaisesRegex(PlanSchemaError, "requires one task"):
            convert_itree_tasks_md(source.replace("### Unit 2: T002", ""), self.file.parent.name)
        with self.assertRaisesRegex(PlanSchemaError, "single positive"):
            convert_itree_tasks_md(source.replace("14571", "0"), self.file.parent.name)

    def test_numbered_unit_preserves_published_inline_agent(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import parse_plan_dict
        from speckit_structured.render import render_tasks_markdown

        source = self.ledger.replace("Read a receipt", "Read a receipt. Agent: open-high.")
        source = source.replace('"pending":"service exercise"', '"pending": "service exercise"')
        data, states = convert_itree_tasks_md(source, self.file.parent.name)
        data["units"][0]["id"] = "1"
        self.assertEqual(data["units"][0]["agent_class"], "open-high")
        view = render_tasks_markdown(parse_plan_dict(data), states)

        def first_unit(text):
            return text.split("### Unit 1: T001")[1].split("### Unit ")[0].strip()

        self.assertEqual(first_unit(view), first_unit(source))
        self.file.with_name("plan.json").write_text(json.dumps(data))
        self.file.write_text(view)
        self.assert_next()
        data["units"][0]["agent_class"] = "frontier"
        self.assertIn("Agent: frontier\n", render_tasks_markdown(parse_plan_dict(data), states))

    def test_checkpoint_preserves_fractional_hours(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import PlanSchemaError, parse_plan_dict
        from speckit_structured.render import render_tasks_markdown

        source = self.ledger.replace("Budget: 2h", "Budget: 0.5h", 1).replace("Budget: 2h", "Budget: 1.5h")
        data, states = convert_itree_tasks_md(source, self.file.parent.name)
        self.assertEqual([row["budget_hours"] for row in data["units"]], [0.5, 1.5])
        self.assertEqual(data["milestones"][0]["budget_hours"], 2)
        self.file.with_name("plan.json").write_text(json.dumps(data))
        view = render_tasks_markdown(parse_plan_dict(data), states)
        self.assertIn("Budget: 0.5h", view)
        self.assertIn("Budget: 1.5h", view)
        self.file.write_text(view)
        self.assert_next()
        for rows in ("milestones", "units"):
            for invalid in (False, True, 0, -0.5, "1.5", float("nan"), float("inf")):
                wrong = json.loads(json.dumps(data))
                wrong[rows][0]["budget_hours"] = invalid
                with self.assertRaisesRegex(PlanSchemaError, "budget_hours"):
                    parse_plan_dict(wrong)

    def test_plan_retains_only_the_task_limits_that_were_supplied(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import PlanSchemaError, parse_plan_dict
        from speckit_structured.render import render_tasks_markdown

        data, states = convert_itree_tasks_md(self.ledger, self.file.parent.name)
        data["tasks"][1]["token_budget"] = 14571
        plan = parse_plan_dict(data)
        tasks = plan.to_dict()["tasks"]
        self.assertNotIn("token_budget", tasks[0])
        self.assertEqual(tasks[1]["token_budget"], 14571)
        view = render_tasks_markdown(plan, states)
        self.assertEqual(view.count("Token budget:"), 1)
        header = view.split("### Unit U02: T002")[1].split("- [ ] T002")[0]
        self.assertIn("Token budget: 14571\n", header)
        for invalid in (True, 0, -4, 2.5, "14571", None):
            data["tasks"][1]["token_budget"] = invalid
            with self.assertRaisesRegex(PlanSchemaError, "token_budget"):
                parse_plan_dict(data)

    def test_structured_checkpoint_requires_the_matching_plan(self):
        import sys
        sys.path.insert(0, str(REPOSITORY / "spec-kit/structured/src"))
        self.addCleanup(sys.path.pop, 0)
        from speckit_structured.convert import convert_itree_tasks_md
        from speckit_structured.plan import parse_plan_dict
        from speckit_structured.render import render_tasks_markdown

        data, states = convert_itree_tasks_md(self.ledger, self.file.parent.name)
        plan = self.file.with_name("plan.json")
        plan.write_text(json.dumps(data))
        self.file.write_text(render_tasks_markdown(parse_plan_dict(data), states))
        self.assert_next()
        subprocess.run(["git", "add", "specs"], cwd=self.root, check=True)
        tree = subprocess.check_output(["git", "write-tree"], cwd=self.root, text=True).strip()
        data["tasks"][1]["acceptance"] = "accept any amount"
        plan.write_text(json.dumps(data))
        stale = self.read()
        self.assertNotEqual(stale.returncode, 0)
        self.assertIn("view does not match plan.json", stale.stderr)
        self.assert_next(tree)


if __name__ == "__main__":
    unittest.main()
