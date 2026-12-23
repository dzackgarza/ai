import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HELPER = Path(__file__).resolve().parents[2] / "spec-kit/workflows/git-stage.py"
RUN = "5824d43d"
STEP = "git-push-reproduce"


class NativePushWithoutOutgoingTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="native-push-")
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.hosted = root / "hosted.git"
        transport = root / "transport"
        transport.write_text(
            '#!/bin/sh\ncase "$*" in\n'
            f"*git-receive-pack*) exec git-receive-pack '{self.hosted}';;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.hook_log = root / "pre-push.log"
        self.env = {
            key: value
            for key, value in os.environ.items()
            if key not in {"SPECKIT_TRIVIAL", "SPECKIT_GIT_RUN", "SPECKIT_GIT_STEP"}
        }
        self.env.update(
            {
                "GIT_CONFIG_GLOBAL": os.devnull,
                "GIT_CONFIG_COUNT": "0",
                "GIT_SSH_COMMAND": str(transport),
                "GIT_AUTHOR_NAME": "fixture",
                "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
                "GIT_COMMITTER_NAME": "fixture",
                "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
            }
        )
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True)
        self.work = root / "work"
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.work)], check=True)
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        self.git("config", "core.hooksPath", ".git/hooks")
        (self.work / ".git/info/exclude").write_text(".specify/\n")
        self.commit("start")
        self.git("push", "-q", "origin", "main")
        hook = self.work / ".git/hooks/pre-push"
        hook.write_text(
            '#!/bin/sh\nrefs=$(cat)\n'
            f"printf 'invoked\\n%s\\n' \"$refs\" >> '{self.hook_log}'\n"
            'test -n "$refs" || { echo "no ref lines on stdin" >&2; exit 1; }\n'
        )
        hook.chmod(0o755)
        runs = self.work / ".specify/workflows/runs" / RUN
        runs.mkdir(parents=True)
        (runs / "state.json").write_text(
            json.dumps(
                {
                    "run_id": RUN,
                    "workflow_id": "owner-sdd",
                    "status": "running",
                    "current_step_id": STEP,
                    "inputs": {},
                    "step_results": {},
                }
            )
        )

    def git(self, *args, cwd=None):
        return subprocess.run(
            ["git", *args], cwd=cwd or self.work, env=self.env, capture_output=True, text=True, check=True
        ).stdout.strip()

    def commit(self, text):
        (self.work / "work.txt").write_text(text + "\n")
        self.git("add", "work.txt")
        self.git("commit", "-q", "-m", text)
        return self.git("rev-parse", "HEAD")

    def push_step(self):
        return subprocess.run(
            ["python3", str(HELPER), "push"],
            cwd=self.work,
            env={**self.env, "SPECKIT_GIT_RUN": RUN, "SPECKIT_GIT_STEP": STEP},
            capture_output=True,
            text=True,
        )

    def test_published_head_skips_the_push(self):
        head = self.git("rev-parse", "HEAD")
        result = self.push_step()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"published": head})
        self.assertFalse(self.hook_log.exists(), self.hook_log.read_text() if self.hook_log.exists() else "")
        self.assertEqual(self.git("rev-parse", "main", cwd=self.hosted), head)

    def test_outgoing_commit_pushes_through_the_hook(self):
        start = self.git("rev-parse", "HEAD")
        head = self.commit("outgoing")
        result = self.push_step()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"published": head})
        self.assertEqual(self.git("rev-parse", "main", cwd=self.hosted), head)
        self.assertEqual(
            self.hook_log.read_text().split(),
            ["invoked", "HEAD", head, "refs/heads/main", start],
        )


if __name__ == "__main__":
    unittest.main(verbosity=2)
