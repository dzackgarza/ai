import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2]
FLOW = SOURCE / "spec-kit/workflows/formal/.lake/build/bin/flow"
FEATURE = "specs/001-process"


class WorkflowDesignTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="workflow-design-test-")))
        self.project = self.home / "project"
        self.run_directory = self.project / ".specify/workflows/runs/aaaa1111"
        self.run_directory.mkdir(parents=True)
        definitions = self.home / "ai/spec-kit/workflows"
        definitions.mkdir(parents=True)
        shutil.copy2(SOURCE / "spec-kit/workflows/disk-repair.yml", definitions)
        self.definition = definitions / "disk-repair.yml"
        (self.project / FEATURE).mkdir(parents=True)
        (self.project / FEATURE / "research.md").write_text("Observation F-1 holds.\n")
        (self.project / FEATURE / "plan.md").write_text("The plan answers F-1.\n")
        (self.run_directory / "state.json").write_text(
            json.dumps({"inputs": {"work_unit": f"design:{FEATURE}:shorten the gate"}})
        )
        (self.run_directory / "work.md").write_text(self.notes("F-1"))
        self.env = {**os.environ, "HOME": str(self.home), "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}
        self.git("init", "-q", "-b", "main")
        self.git("add", "specs")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.com", "commit", "-qm", "fixture")

    def notes(self, finding, refused_by="compiler-before", not_done="none"):
        return (
            f"Finding: {finding}\nWorkflow: disk-repair\nDecision: attribute\n"
            "Shortcut: Name a process without looking at what it wrote.\n"
            f"Refused by: {refused_by}\nNot done: {not_done}\n"
            "Standard: Process accounting of the operating system.\n"
        )

    def git(self, *arguments):
        subprocess.run(["git", "-c", "core.hooksPath=/dev/null", *arguments], cwd=self.project, env=self.env, check=True)

    def design(self, *arguments):
        return subprocess.run(
            [str(FLOW), "design", *arguments], cwd=self.project, env=self.env, capture_output=True, text=True,
        )

    def test_a_committed_document_is_read_at_its_revision(self):
        read = self.design("document", "aaaa1111", "research.md")
        self.assertEqual(read.returncode, 0, read.stderr)
        self.assertEqual(
            (json.loads(read.stdout)["path"], json.loads(read.stdout)["content"]),
            (f"{FEATURE}/research.md", "Observation F-1 holds.\n"),
        )

    def test_a_document_with_an_uncommitted_change_is_refused(self):
        (self.project / FEATURE / "research.md").write_text("Observation F-1 fails.\n")
        read = self.design("document", "aaaa1111", "research.md")
        self.assertNotEqual(read.returncode, 0, read.stdout)
        self.assertIn(f"Commit the current {FEATURE}/research.md", read.stderr)

    def test_a_finding_that_the_plan_does_not_cite_is_refused(self):
        (self.run_directory / "work.md").write_text(self.notes("F-12"))
        (self.project / FEATURE / "research.md").write_text("Observation F-12 holds.\n")
        self.git("-c", "user.name=Fixture", "-c", "user.email=fixture@example.com", "commit", "-qam", "finding")
        proposed = self.design("proposal", "aaaa1111", "plan.md", f"{FEATURE}/research.md")
        self.assertNotEqual(proposed.returncode, 0, proposed.stdout)
        self.assertIn("Cite the same finding IDs", proposed.stderr)

    def test_an_installed_decision_is_changed_only_when_its_text_differs(self):
        proposed = self.design("proposal", "aaaa1111", "plan.md", f"{FEATURE}/research.md")
        self.assertEqual(proposed.returncode, 0, proposed.stderr)
        plan = json.loads(proposed.stdout)
        self.assertEqual((plan["findings"], plan["name"], plan["decision"]), (["F-1"], "disk-repair", "attribute"))
        self.assertIn("attribute_result", plan["before"])
        self.assertEqual(plan["digest"], hashlib.sha256(plan["before"].encode()).hexdigest())
        check = ("installed", "disk-repair", "attribute", plan["digest"])
        answers = (plan["refused_by"], plan["not_done"])
        unchanged = self.design(*check, "change", *answers)
        self.assertNotEqual(unchanged.returncode, 0, unchanged.stdout)
        self.assertIn("The planned decision is unchanged", unchanged.stderr)
        self.definition.write_text(self.definition.read_text().replace("attribute_result", "attributed_result"))
        changed = self.design(*check, "change", *answers)
        self.assertEqual(changed.returncode, 0, changed.stderr)
        self.assertIn("attributed_result", json.loads(changed.stdout)["after"])

    def test_a_plan_that_does_not_say_what_a_hurried_agent_does_is_refused(self):
        (self.run_directory / "work.md").write_text("Finding: F-1\nWorkflow: disk-repair\nDecision: attribute\n")
        proposed = self.design("proposal", "aaaa1111", "plan.md", f"{FEATURE}/research.md")
        self.assertNotEqual(proposed.returncode, 0, proposed.stdout)
        self.assertIn("Shortcut: ", proposed.stderr)

    def test_a_plan_that_names_no_standard_mechanism_is_refused(self):
        notes = self.notes("F-1")
        (self.run_directory / "work.md").write_text(notes[: notes.index("Standard: ")])
        proposed = self.design("proposal", "aaaa1111", "plan.md", f"{FEATURE}/research.md")
        self.assertNotEqual(proposed.returncode, 0, proposed.stdout)
        self.assertIn("Standard: ", proposed.stderr)

    def test_a_check_or_result_that_the_installed_definition_lacks_is_refused(self):
        check = ("installed", "disk-repair", "attribute", "", "reuse")
        for answers, reason in (
            (("audit", "none"), "No program step audit"),
            (("correct", "none"), "No program step correct"),
            (("compiler-before", "unattributed"), "has no result unattributed"),
            (("compiler-before", "reject"), "has no result reject"),
        ):
            with self.subTest(answers=answers):
                refused = self.design(*check, *answers)
                self.assertNotEqual(refused.returncode, 0, refused.stdout)
                self.assertIn(reason, refused.stderr)
        for answers in (("compiler-before", "attributed"), ("none", "none")):
            with self.subTest(answers=answers):
                accepted = self.design(*check, *answers)
                self.assertEqual(accepted.returncode, 0, accepted.stderr)


if __name__ == "__main__":
    unittest.main()
