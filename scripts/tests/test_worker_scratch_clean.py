"""The cleanup of worker checkouts keeps what no remote has."""

import os
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "worker-scratch-clean"


class WorkerScratchCleanTest(unittest.TestCase):
    def setUp(self) -> None:
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="worker-scratch-"))).resolve()
        self.clones = self.home / "gitclones"
        self.clones.mkdir()
        self.temporary = self.home / "temporary"
        self.temporary.mkdir()
        self.origin = self.home / "origin.git"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", self.origin], check=True)
        first = self.clone("first")
        self.commit(first, "Initial")
        self.git(first, "push", "-q", "origin", "HEAD:main")

    def git(self, tree: Path, *arguments: str) -> None:
        subprocess.run(["git", "-C", tree, "-c", "core.hooksPath=/dev/null", "-c", "user.name=Test",
                        "-c", "user.email=test@example.org", *arguments], check=True, capture_output=True)

    def clone(self, name: str) -> Path:
        tree = self.clones / name
        subprocess.run(["git", "clone", "-q", self.origin, tree], check=True, capture_output=True)
        return tree

    def commit(self, tree: Path, message: str) -> None:
        self.git(tree, "commit", "-qm", message, "--allow-empty")

    def clean(self) -> None:
        old = time.time() - 7200
        for tree in self.clones.glob("hourly-*"):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (old, old), follow_symlinks=False)
        env = {**os.environ, "HOME": str(self.home), "TMPDIR": str(self.temporary)}
        done = subprocess.run(["python3", SCRIPT], env=env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)

    def test_worker_links_expire_only_run_directories(self) -> None:
        state = self.home / ".local/state"
        shared = self.home / "Dropbox/repos/.local/state/chat-on-steroids"
        state.mkdir(parents=True)
        review = shared / "pr-review"
        audit = shared / "issue-audit"
        (state / "hourly-pr-review").symlink_to(review)
        (state / "github-issue-spec-audit").symlink_to(audit)
        external = self.home / "other"
        (state / "hourly-implementation-worktrees").symlink_to(external)
        expired = [review / "tmp/pr-review-123", review / "run.abc", audit / "run.xyz"]
        kept = [review / "cache", review / "playwright-browsers", review / "tmp/unknown",
                review / "run.locked", audit / "state", external / "run.xyz", review / "run.nested",
                audit / "run.unfinished"]
        for path in expired + kept:
            path.mkdir(parents=True, exist_ok=True)
            (path / "data").touch()
        (review / "run.locked/worker.lock").touch()
        (audit / "run.unfinished/state.json").touch()
        self.clone(str(review / "run.nested/checkout"))
        (review / "state.json").touch()
        old = time.time() - 7200
        for path in self.home.rglob("*"):
            os.utime(path, (old, old), follow_symlinks=False)
        (audit / "run.fresh").mkdir()
        self.clean()
        for path in expired:
            self.assertFalse(path.exists(), path)
        for path in kept:
            self.assertTrue((path / "data").exists(), path)
        self.assertTrue((review / "state.json").exists())
        self.assertTrue((audit / "run.fresh").is_dir())

    def test_expired_worker_checkouts_outside_gitclones(self) -> None:
        state = self.home / ".local/state"
        paths = [state / "hourly-implementation-local/project-42-job",
                 state / "coordinator/experiment/checkout"]
        for path in paths:
            path.parent.mkdir(parents=True)
            self.clone(str(path))
        other = state / "coordinator/in-progress/checkout"
        other.mkdir(parents=True)
        (other / "draft").touch()
        dirty = self.clone(str(state / "hourly-implementation-local/project-43-job"))
        (dirty / "draft").touch()
        old = time.time() - 7200
        for path in [*paths, other, dirty]:
            for item in (*path.rglob("*"), path):
                os.utime(item, (old, old), follow_symlinks=False)
        self.clean()
        for path in paths:
            self.assertFalse(path.exists())
        for path in (other, dirty):
            self.assertTrue((path / "draft").exists())

    def test_a_full_clone_goes_only_when_a_remote_has_all_of_it(self) -> None:
        published = self.clone("hourly-published")
        plain = self.clones / "hourly-plain"
        plain.mkdir()
        (plain / "output").write_text("scratch")
        ahead = self.clone("hourly-ahead")
        self.commit(ahead, "Not pushed")
        branch = self.clone("hourly-branch")
        self.git(branch, "switch", "-qc", "side")
        self.commit(branch, "Not pushed, on another branch")
        self.git(branch, "switch", "-q", "main")
        stashed = self.clone("hourly-stashed")
        (stashed / "work").write_text("work")
        self.git(stashed, "stash", "push", "-qu")
        changed = self.clone("hourly-changed")
        (changed / "work").write_text("work")
        running = self.clone("hourly-running")
        (running / ".git/info/exclude").write_text(".specify/\n")
        run = running / ".specify/workflows/runs/aaaa"
        run.mkdir(parents=True)
        (run / "state.json").write_text("{}")
        self.clean()
        self.assertFalse(published.exists())
        self.assertFalse(plain.exists())
        for kept in (ahead, branch, stashed, changed, running):
            self.assertTrue(kept.exists(), kept.name)


if __name__ == "__main__":
    unittest.main()
