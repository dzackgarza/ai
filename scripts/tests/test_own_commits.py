import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HELPER = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"


class OwnCommitTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="own-commits-")
        self.addCleanup(temp.cleanup)
        self.workspace = Path(temp.name) / "work"
        self.hosted = Path(temp.name) / "hosted.git"
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.workspace)], check=True)
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True)
        transport = Path(temp.name) / "transport"
        transport.write_text(
            "#!/bin/sh\ncase \"$*\" in\n"
            f"*git-receive-pack*) exec git-receive-pack '{self.hosted}';;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.env = {
            **os.environ, "GIT_SSH_COMMAND": str(transport),
            "GIT_AUTHOR_NAME": "fixture", "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture", "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        for name in ("SPECKIT_TRIVIAL", "SPECKIT_GIT_RUN", "SPECKIT_GIT_STEP"):
            self.env.pop(name, None)
        self.git("config", "core.hooksPath", ".git/hooks")
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        (self.workspace / "README.md").write_text("fixture\n")
        self.git("add", "README.md")
        self.git("commit", "-q", "-m", "Start the fixture")
        self.git("push", "-q", "origin", "main")
        hooks = self.workspace / ".git/hooks"
        (hooks / "pre-commit").write_text(f"#!/bin/sh\nexec '{HELPER}' stage guard-commit\n")
        (hooks / "pre-push").write_text(
            f"#!/bin/sh\nrefs=$(mktemp)\ncat > \"$refs\"\nexec '{HELPER}' stage guard-push \"$2\" \"$refs\"\n"
        )
        for hook in ("pre-commit", "pre-push"):
            (hooks / hook).chmod(0o755)
        self.git("config", "speckit.nativeGit", "true")

    def git(self, *args, trivial=False):
        env = {**self.env, "SPECKIT_TRIVIAL": "1"} if trivial else self.env
        return subprocess.run(["git", *args], cwd=self.workspace, env=env, capture_output=True, text=True)

    def edit(self, path, text):
        (self.workspace / path).parent.mkdir(parents=True, exist_ok=True)
        (self.workspace / path).write_text(text)
        self.git("add", path)

    def remote_main(self):
        return subprocess.run(["git", "--git-dir", str(self.hosted), "rev-parse", "main"], capture_output=True, text=True).stdout.strip()

    def test_trivial_commit_and_push_pass(self):
        self.edit("README.md", "fixture, corrected\n")
        self.assertEqual(self.git("commit", "-q", "-m", "Correct the README", trivial=True).returncode, 0)
        pushed = self.git("push", "-q", "origin", "main", trivial=True)
        self.assertEqual(pushed.returncode, 0, pushed.stderr)
        self.assertEqual(self.remote_main(), self.git("rev-parse", "HEAD").stdout.strip())

    def test_workflow_definition_commit_and_push_pass(self):
        self.edit("spec-kit/workflows/owner-sdd.yml", "schema_version: '1.0'\n")
        committed = self.git("commit", "-q", "-m", "Edit a workflow definition")
        self.assertEqual(committed.returncode, 0, committed.stderr)
        pushed = self.git("push", "-q", "origin", "main")
        self.assertEqual(pushed.returncode, 0, pushed.stderr)
        self.assertEqual(self.remote_main(), self.git("rev-parse", "HEAD").stdout.strip())

    def test_raw_commit_and_push_are_refused(self):
        start = self.git("rev-parse", "HEAD").stdout.strip()
        self.edit("README.md", "raw\n")
        committed = self.git("commit", "-q", "-m", "Raw commit")
        self.assertNotEqual(committed.returncode, 0)
        self.assertEqual(self.git("rev-parse", "HEAD").stdout.strip(), start)
        self.assertEqual(self.git("commit", "-q", "-m", "Trivial commit", trivial=True).returncode, 0)
        pushed = self.git("push", "-q", "origin", "main")
        self.assertNotEqual(pushed.returncode, 0)
        self.assertIn("SPECKIT_TRIVIAL=1 git push", pushed.stderr)
        self.assertEqual(self.remote_main(), start)


if __name__ == "__main__":
    unittest.main()
