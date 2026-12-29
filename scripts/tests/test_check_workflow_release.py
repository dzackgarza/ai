import hashlib
import json
from pathlib import Path
import os
import subprocess
import sys
import tempfile
import unittest

CHECK = Path(__file__).resolve().parents[1] / "check_workflow_release.py"
FORMAL = "spec-kit/workflows/formal"
SOURCE, SHARED, INSTALLED = f"{FORMAL}/Author.lean", "spec-kit/workflows/a.yml", ".specify/workflows/a/workflow.yml"
MANIFEST = f"{FORMAL}/manifest.json"


class WorkflowReleaseTest(unittest.TestCase):
    def setUp(self):
        self.repo = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="workflow-release-test-")))
        self.env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        self.env |= {"GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "test")
        self.git("config", "user.email", "test@example.org")
        for path in (SOURCE, SHARED, INSTALLED):
            self.write(path, "first\n")
        self.write("README.md", "first\n")
        self.release()
        self.git("add", "-A")
        self.git("commit", "-q", "-m", "first")

    def git(self, *command):
        subprocess.run(["git", *command], cwd=self.repo, env=self.env, check=True, capture_output=True, timeout=60)

    def write(self, path, content):
        (self.repo / path).parent.mkdir(parents=True, exist_ok=True)
        (self.repo / path).write_text(content)

    def release(self):
        digest = lambda path: hashlib.sha256((self.repo / path).read_bytes()).hexdigest()
        self.write(MANIFEST, json.dumps({
            "sources": {"Author.lean": digest(SOURCE)}, "native": {"a.yml": digest(SHARED)},
            "installed": {INSTALLED: digest(INSTALLED)}, "generated": {},
        }))

    def check(self, *options):
        self.git("add", "-A")
        return subprocess.run([sys.executable, str(CHECK), *options], cwd=self.repo, env=self.env,
                              capture_output=True, text=True, timeout=60)

    def test_commit_prepares_a_changed_source_but_refuses_the_stale_index(self):
        self.write("justfile", "[private]\ngenerate-workflows:\n    @echo prepared > generated\n")
        self.git("add", "justfile")
        self.git("commit", "-qm", "Provide the release generator")
        self.write(SOURCE, "second\n")
        self.assertEqual(self.check("--prepare").returncode, 1)
        self.assertTrue((self.repo / "generated").is_file())
        self.git("diff", "--cached", "--exit-code", "--", MANIFEST, "generated")
        (self.repo / "generated").unlink()
        self.write(SHARED, "handwritten\n")
        self.assertEqual(self.check("--prepare").returncode, 1)
        self.assertFalse((self.repo / "generated").exists())
        self.assertEqual((self.repo / SHARED).read_text(), "handwritten\n")

    def test_build_configuration_is_a_source_and_still_requires_regeneration(self):
        config = f"{FORMAL}/lakefile.toml"
        self.write("justfile", "[private]\ngenerate-workflows:\n    @echo prepared > generated\n")
        self.write(config, "first\n")
        manifest = json.loads((self.repo / MANIFEST).read_text())
        manifest["sources"]["lakefile.toml"] = manifest["sources"]["Author.lean"]
        self.write(MANIFEST, json.dumps(manifest))
        self.git("add", "-A")
        self.git("commit", "-qm", "Record build inputs")
        self.write(config, "second\n")
        result = self.check("--prepare")
        self.assertEqual(result.returncode, 1)
        self.assertIn(config, result.stderr)
        self.assertTrue((self.repo / "generated").is_file())
        self.git("diff", "--cached", "--exit-code", "--", MANIFEST, "generated")

    def test_a_definition_changed_by_hand_is_refused(self):
        for path in (SOURCE, SHARED, INSTALLED):
            with self.subTest(path=path):
                self.write(path, "by hand\n")
                refused = self.check()
                self.assertEqual(refused.returncode, 1)
                self.assertIn(path, refused.stderr)
                self.write(path, "first\n")
                self.assertEqual(self.check().returncode, 0)

    def test_a_definition_that_the_record_does_not_name_is_refused(self):
        self.write("spec-kit/workflows/b.yml", "by hand\n")
        self.assertIn("spec-kit/workflows/b.yml", self.check().stderr)

    def test_a_removed_definition_is_refused(self):
        (self.repo / INSTALLED).unlink()
        self.assertIn(INSTALLED, self.check().stderr)

    def test_a_generated_release_and_other_changes_are_accepted(self):
        self.write("README.md", "second\n")
        self.assertEqual(self.check().returncode, 0)
        for path in (SOURCE, SHARED, INSTALLED):
            self.write(path, "second\n")
        self.release()
        self.assertEqual(self.check().returncode, 0)


if __name__ == "__main__":
    unittest.main()
