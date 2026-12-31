import json
import os
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/git-stage.py"
READER = Path.home() / "ai-review-ci/tool-artifacts/scripts/pytest_history.py"
FIXTURES = REPOSITORY / "scripts/tests/fixtures/native-git"
RECORD = FIXTURES / "record_timing_run.py"
RUN = "0123abcd"


def recorder_python() -> str:
    command = shutil.which("ai-review-ci")
    if command is None:
        raise RuntimeError("Install the released ai-review-ci; every native commit runs ai-review-ci timing-publish.")
    if shutil.which("rclone") is None:
        raise RuntimeError("Install rclone; ai-review-ci timing-publish sends the runs of a cut to the archive with it.")
    return Path(command).read_text().splitlines()[0].removeprefix("#!").strip()


class NativeTimingPublicationTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="native-timing-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.work = self.root / "work"
        hosted = self.root / "hosted.git"
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.work)], check=True)
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(hosted)], check=True)
        self.hosted = hosted
        self.python = recorder_python()
        self.env = {
            key: value
            for key, value in os.environ.items()
            if not key.startswith(("SPECKIT_", "GIT_INDEX_FILE", "AI_REVIEW_CI_TIMING_RUN", "TRACEPARENT", "TRACESTATE"))
        }
        self.env.update(
            {
                "GIT_SSH_COMMAND": str(FIXTURES / "ssh-transport"),
                "FIXTURE_HOSTED": str(hosted),
                "FIXTURE_RECORDER_PYTHON": self.python,
                "FIXTURE_RECORD": str(RECORD),
                "FIXTURE_HELPER": str(HELPER),
                "GIT_AUTHOR_NAME": "fixture",
                "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
                "GIT_COMMITTER_NAME": "fixture",
                "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
                "GIT_CONFIG_COUNT": "0",
                "AI_REVIEW_CI_TIMING_ARCHIVE": str(self.root / "archive"),
            }
        )
        self.git("config", "core.hooksPath", ".git/hooks")
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        (self.work / ".git/info/exclude").write_text(".specify/\n")
        (self.work / "src.txt").write_text("base\n")
        self.git("add", "src.txt")
        self.git("commit", "-q", "-m", "Base")
        self.git("push", "-q", "origin", "main")
        shutil.copy2(FIXTURES / "pre-commit-timing", self.work / ".git/hooks/pre-commit")
        self.git("config", "speckit.nativeGit", "true")
        self.runs = self.work / ".specify/workflows/runs" / RUN
        self.runs.mkdir(parents=True)

    def git(self, *args, cwd=None):
        return subprocess.run(
            ["git", *args], cwd=cwd or self.work, env=self.env, capture_output=True, text=True, check=True
        ).stdout.strip()

    def record(self, name, cwd=None):
        return subprocess.run(
            [self.python, "-I", str(RECORD), str(cwd or self.work), name],
            env=self.env, capture_output=True, text=True, check=True,
        ).stdout.strip()

    def pending(self):
        store = Path(self.git("rev-parse", "--path-format=absolute", "--git-common-dir")) / "ai-review-ci/timing/pending"
        return {path.name.removesuffix(".jsonl") for path in store.glob("*.jsonl")}

    def archive(self):
        return self.root / "archive/dzackgarza/fixture"

    def published(self):
        return sorted(path.name.removesuffix(".jsonl") for path in self.archive().glob("*.jsonl"))

    def tracked_records(self, revision="HEAD"):
        return self.git("ls-tree", "-r", "--name-only", revision, "--", "records/timing")

    def checkpoint(self, step="git-commit-plan", task_ids=None, listing=None, message="Checkpoint", change=True):
        state = {
            "run_id": RUN,
            "workflow_id": "owner-sdd",
            "status": "running",
            "current_step_id": f"plan-stage:{step}",
            "inputs": {"task_ids": task_ids} if task_ids else {},
            "step_results": {},
        }
        (self.runs / "state.json").write_text(json.dumps(state))
        if change:
            with (self.work / "src.txt").open("a") as source:
                source.write(f"{time.monotonic_ns()}\n")
            self.git("add", "src.txt")
        if message is not None:
            (self.runs / "commit-message.txt").write_text(message)
        if listing is not None:
            (self.runs / "commit-paths.txt").write_text("".join(f"{path}\n" for path in listing))
        return subprocess.run(
            ["python3", str(HELPER), "commit"],
            cwd=self.work,
            env={**self.env, "SPECKIT_GIT_RUN": RUN, "SPECKIT_GIT_STEP": step},
            capture_output=True, text=True,
        )

    def committed(self, result):
        self.assertEqual(result.returncode, 0, result.stderr)
        return json.loads(result.stdout)

    def test_cut_publishes_finalized_runs(self):
        first = self.record("first")
        second = self.record("second")
        live = subprocess.Popen(
            [self.python, "-I", str(RECORD), str(self.work), "live", "hold"],
            env=self.env, stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True,
        )
        self.addCleanup(live.wait)
        self.addCleanup(live.stdin.close)
        open_run = live.stdout.readline().strip()
        commit = self.committed(self.checkpoint())["commit"]
        self.assertCountEqual(self.published(), [first, second])
        self.assertEqual(self.tracked_records(commit), "")
        self.assertFalse((self.work / "records").exists())
        self.assertIn(open_run, self.pending())
        self.assertNotIn(first, self.pending())
        self.assertNotIn(second, self.pending())

    def test_cut_includes_other_run_and_worktree_records(self):
        other = self.root / "other"
        self.git("worktree", "add", "-q", "--detach", str(other))
        here = self.record("here")
        there = self.record("there", cwd=other)
        self.committed(self.checkpoint())
        published = self.published()
        self.assertCountEqual(published, [here, there])
        self.assertEqual(len(published), len(set(published)))
        self.assertEqual(self.pending() & {here, there}, set())

    def test_listed_paths_exclude_published_records(self):
        run = self.record("listed")
        commit = self.committed(self.checkpoint(step="git-commit-revise-spec", task_ids="T004", listing=["src.txt"]))["commit"]
        changed = self.git("show", "--name-only", "--format=", commit).splitlines()
        self.assertCountEqual(changed, ["src.txt"])
        self.assertIn(run, self.published())
        self.assertNotIn("Spec-Kit-Undeclared", self.git("show", "-s", "--format=%B", commit))
        self.assertFalse((self.runs / "commit-paths.txt").exists())

    def test_post_cut_hook_records_stay_pending(self):
        before = self.pending()
        self.committed(self.checkpoint())
        hooks = self.pending() - before
        self.assertEqual(len(hooks), 1)
        self.assertEqual(set(self.published()) & hooks, set())

    def test_next_checkpoint_publishes_prior_hook_records(self):
        before = self.pending()
        self.committed(self.checkpoint())
        hooks = self.pending() - before
        self.committed(self.checkpoint())
        self.assertTrue(hooks)
        self.assertTrue(hooks <= set(self.published()))
        self.assertEqual(hooks & self.pending(), set())

    def test_trivial_commit_publishes_none(self):
        run = self.record("trivial")
        with (self.work / "src.txt").open("a") as source:
            source.write("trivial\n")
        self.git("add", "src.txt")
        subprocess.run(
            ["git", "commit", "-q", "-m", "Trivial"],
            cwd=self.work, env={**self.env, "SPECKIT_TRIVIAL": "1"}, check=True, capture_output=True,
        )
        self.assertEqual(self.published(), [])
        self.assertIn(run, self.pending())
        self.assertFalse((self.work / "records/timing").exists())

    def test_commit_step_without_commit_publishes_none(self):
        run = self.record("idle")
        self.assertIsNone(self.committed(self.checkpoint(step="git-commit-revise-spec", task_ids="T004", message=None, change=False))["commit"])
        self.assertIsNone(self.committed(self.checkpoint(change=False))["commit"])
        self.assertIn(run, self.pending())
        self.assertEqual(self.published(), [])
        self.assertFalse((self.work / "records/timing").exists())

    def test_checkpoint_writes_no_record_into_the_checkout(self):
        shutil.copyfile(REPOSITORY / ".gitignore", self.work / ".gitignore")
        self.git("add", ".gitignore")
        run = self.record("archived")
        commit = self.committed(self.checkpoint())["commit"]
        self.assertIn(run, self.published())
        self.assertEqual(self.tracked_records(commit), "")
        self.assertFalse((self.work / "records").exists())
        self.assertEqual(self.git("status", "--porcelain", "--ignored", "--", "records"), "")

    def test_fresh_checkout_reads_archived_records(self):
        shutil.copyfile(REPOSITORY / ".gitignore", self.work / ".gitignore")
        self.git("add", ".gitignore")
        first = self.record("fresh-first")
        second = self.record("fresh-second")
        self.committed(self.checkpoint())
        self.git("push", "-q", "origin", "main")
        fresh = self.root / "fresh"
        subprocess.run(["git", "clone", "-q", str(self.hosted), str(fresh)], env=self.env, check=True)
        read = subprocess.run(
            ["uv", "run", "--quiet", str(READER), str(self.archive()), "fresh-"],
            cwd=fresh, env=self.env, capture_output=True, text=True,
        )
        self.assertEqual(read.returncode, 0, read.stderr)
        for name, run in (("fresh-first", first), ("fresh-second", second)):
            self.assertEqual(read.stdout.count(f"true {name}\n"), 1, read.stdout)
            self.assertEqual(read.stdout.count(run.split("-", 1)[0]), 1, read.stdout)
        self.assertNotIn("(pending)", read.stdout)

    def test_finalization_failure_keeps_pending(self):
        runs = [self.record("moved-one"), self.record("moved-two")]
        store = Path(self.git("rev-parse", "--path-format=absolute", "--git-common-dir")) / "ai-review-ci/timing/pending"
        blocker = store / "zz-unreadable.jsonl"
        blocker.mkdir()
        head = self.git("rev-parse", "HEAD")
        failed = self.checkpoint()
        self.assertNotEqual(failed.returncode, 0)
        self.assertIn("Timing publication failed", failed.stderr)
        self.assertEqual(self.git("rev-parse", "HEAD"), head)
        self.assertEqual(self.git("diff", "--cached", "--name-only", "--", "records/timing"), "")
        blocker.rmdir()
        resumed = subprocess.run(
            ["python3", str(HELPER), "commit"],
            cwd=self.work,
            env={**self.env, "SPECKIT_GIT_RUN": RUN, "SPECKIT_GIT_STEP": "git-commit-plan"},
            capture_output=True, text=True,
        )
        commit = self.committed(resumed)["commit"]
        self.assertEqual(self.git("rev-parse", f"{commit}^"), head)
        published = self.published()
        self.assertEqual(self.tracked_records(commit), "")
        for run in runs:
            self.assertEqual(published.count(run), 1)
        self.assertEqual(self.pending() & set(runs), set())


if __name__ == "__main__":
    unittest.main(argv=[sys.argv[0], *sys.argv[1:]], verbosity=2)
