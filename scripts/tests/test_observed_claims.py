"""What an agent claims at a gate is compared with the repository by the step after the gate."""

import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
RUN = "0a1b2c3d"
FEATURE = "specs/001-fixture"


class ObservedClaimsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="observed-claims-")
        self.addCleanup(temp.cleanup)
        self.work = Path(temp.name) / "work"
        self.hosted = Path(temp.name) / "hosted.git"
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.work)], check=True)
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True)
        transport = Path(temp.name) / "transport"
        transport.write_text(
            "#!/bin/sh\ncase \"$*\" in\n"
            f"*git-receive-pack*) exec git-receive-pack '{self.hosted}';;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.env = {
            **os.environ,
            "GIT_SSH_COMMAND": str(transport),
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
            "SPECKIT_GIT_RUN": RUN,
        }
        for name in ("GIT_CONFIG_COUNT", "GIT_INDEX_FILE", "SPECKIT_GIT_STEP"):
            self.env.pop(name, None)
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        (self.work / ".git/info/exclude").write_text(".specify/\n")
        self.spec = self.work / FEATURE / "spec.md"
        self.spec.parent.mkdir(parents=True)
        (self.work / FEATURE / "tasks.md").write_text(
            "# Work unit [#7](https://github.com/dzackgarza/fixture/issues/7)\n"
        )
        self.git("add", "specs")
        self.git("commit", "-qm", "Plan the feature")
        self.git("push", "-q", "origin", "main")
        self.started(FEATURE)

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.work, env=self.env, check=True)

    def started(self, unit):
        run = self.work / ".specify/workflows/runs" / RUN
        run.mkdir(parents=True, exist_ok=True)
        state = {"run_id": RUN, "workflow_id": "owner-sdd", "inputs": {"work_unit": unit}}
        (run / "state.json").write_text(json.dumps(state))

    def observe(self, *what):
        return subprocess.run(
            [str(FLOW), "observe", *what], cwd=self.work, env=self.env,
            capture_output=True, text=True, timeout=30,
        )

    def test_a_retained_specification_is_at_head_and_unchanged(self):
        self.assertIn("is not at HEAD", self.observe("retained", "spec").stderr)
        self.spec.write_text("# The specification\n")
        self.assertEqual(self.observe("retained", "spec").returncode, 1)
        self.git("add", "specs")
        self.git("commit", "-qm", "Specify the feature")
        for unit in (FEATURE, "dzackgarza/fixture#7"):
            self.started(unit)
            seen = self.observe("retained", "spec")
            self.assertEqual(seen.returncode, 0, seen.stderr)
            self.assertEqual(list(json.loads(seen.stdout)["retained"]), [f"{FEATURE}/spec.md"])
        self.assertEqual(self.observe("retained", "plan").returncode, 1)
        self.spec.write_text("# Another specification\n")
        self.assertIn("differs from the version at HEAD", self.observe("retained", "spec").stderr)

    def test_a_run_without_a_feature_retains_nothing(self):
        self.started("dzackgarza/fixture#8")
        self.assertIn("names no feature directory", self.observe("retained", "spec").stderr)

    def test_a_delivery_is_on_the_remote_branch(self):
        seen = self.observe("published")
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.spec.write_text("# The specification\n")
        self.git("add", "specs")
        self.assertIn("uncommitted changes", self.observe("published").stderr)
        self.git("commit", "-qm", "Specify the feature")
        self.assertIn("not on main of the remote", self.observe("published").stderr)
        self.git("push", "-q", "origin", "main")
        self.assertEqual(self.observe("published").returncode, 0)


if __name__ == "__main__":
    unittest.main()
