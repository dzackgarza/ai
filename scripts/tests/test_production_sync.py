import os
from pathlib import Path
import subprocess
import tempfile
import unittest

SYNC = Path(__file__).resolve().parents[1] / "production-sync"
LAKE = """#!/usr/bin/env bash
echo build >> "$HOME/builds"
[ ! -e "$HOME/broken" ] || exit 1
mkdir -p .lake/build/bin
cp source.lean .lake/build/bin/flow
chmod +x .lake/build/bin/flow
"""


class ProductionSyncTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="production-sync-test-")))
        self.env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        self.env |= {
            "HOME": str(self.home), "PATH": f"{self.home}/bin:{os.environ['PATH']}",
            "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null",
            "GIT_AUTHOR_NAME": "test", "GIT_AUTHOR_EMAIL": "test@example.org",
            "GIT_COMMITTER_NAME": "test", "GIT_COMMITTER_EMAIL": "test@example.org",
        }
        (self.home / "bin").mkdir()
        (self.home / "bin/lake").write_text(LAKE)
        (self.home / "bin/lake").chmod(0o755)
        for name in ("ai", "openmath-status"):
            origin = self.home / "origin" / name
            origin.mkdir(parents=True)
            self.git(origin, "init", "-q", "-b", "main")
            (origin / ".gitignore").write_text(".lake/\n")
            self.commit(origin)
            self.git(self.home, "clone", "-q", origin, self.home / "Dropbox/repos" / name)
        self.origin = self.home / "origin/ai"
        self.flow = self.home / "Dropbox/repos/ai/spec-kit/workflows/formal/.lake/build/bin/flow"

    def git(self, where, *args):
        subprocess.run(["git", *map(str, args)], cwd=where, env=self.env, check=True, capture_output=True, timeout=60)

    def commit(self, where):
        self.git(where, "add", "-A")
        self.git(where, "commit", "-q", "-m", "change")

    def publish(self, content):
        formal = self.origin / "spec-kit/workflows/formal"
        formal.mkdir(parents=True, exist_ok=True)
        (formal / "lakefile.toml").write_text("")
        (formal / "source.lean").write_text(content)
        self.commit(self.origin)

    def sync(self):
        return subprocess.run([str(SYNC)], env=self.env, capture_output=True, text=True, timeout=60)

    def builds(self):
        return len((self.home / "builds").read_text().splitlines())

    def test_a_failed_build_runs_again_and_a_current_one_does_not(self):
        self.publish("first")
        self.assertEqual(self.sync().returncode, 0)
        self.publish("second")
        (self.home / "broken").touch()
        self.assertEqual(self.sync().returncode, 1)
        self.assertEqual(self.sync().returncode, 1)
        (self.home / "broken").unlink()

        done = self.sync()

        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(self.flow.read_text(), "second")
        self.assertEqual(self.builds(), 4)
        self.assertEqual(self.sync().returncode, 0)
        self.assertEqual(self.builds(), 4)


    def test_an_engine_that_is_not_the_pinned_one_is_reported(self):
        receipt = self.home / "tools/specify-cli/uv-receipt.toml"
        self.env["UV_TOOL_DIR"] = str(self.home / "tools")
        (self.origin / "justfile").write_text('specify_cli_release := "second"\n')
        self.publish("first")
        missing = self.sync()
        self.assertEqual(missing.returncode, 1)
        self.assertIn("run just install", missing.stderr)
        receipt.parent.mkdir(parents=True)
        receipt.write_text('requirements = [{ git = "https://example.org/spec-kit.git?rev=first" }]\n')
        self.assertEqual(self.sync().returncode, 1)
        receipt.write_text('requirements = [{ git = "https://example.org/spec-kit.git?rev=second" }]\n')
        current = self.sync()
        self.assertEqual(current.returncode, 0, current.stderr)


if __name__ == "__main__":
    unittest.main()
