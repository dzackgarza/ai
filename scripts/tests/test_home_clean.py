from __future__ import annotations

import os
import pwd
import shutil
import socket
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path


class SageCleanupTest(unittest.TestCase):
    def test_home_recipe_preserves_recently_used_project_cache(self) -> None:
        project = Path(__file__).resolve().parents[2]
        just = shutil.which("just")
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            volume = root / ".local/share/docker/volumes/sage-repos/_data"
            repo = volume / "project"
            subprocess.run(["git", "init", "-q", repo], check=True)
            clones = root / "gitclones"
            clones.mkdir()
            (clones / "project").symlink_to(repo)
            scratch = root / "tmp"
            scratch.mkdir()
            old = time.time() - 2 * 86400
            for name in (".ruff_cache", ".pytest_cache"):
                cache = repo / name
                cache.mkdir()
                tag = cache / "CACHEDIR.TAG"
                tag.write_bytes(b"Signature: 8a477f597d28d172789f06886806bc55\n")
                entry = cache / "entries"
                entry.write_text("existing result")
                os.utime(tag, (old, old))
                os.utime(cache, (old, old))
                if name == ".pytest_cache":
                    os.utime(entry, (old, old))
            env = dict(os.environ, HOME=folder, TMPDIR=str(scratch), REPO=str(project), PATH="/usr/bin:/bin")
            subprocess.run([just, "-f", project / "home-justfile", "clean"], env=env, check=True)
            self.assertTrue((repo / ".ruff_cache/entries").is_file())
            self.assertFalse((repo / ".pytest_cache").exists())

    def test_home_recipe_expires_inactive_temporary_checkouts(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            scratch = root / "tmp"
            scratch.mkdir()
            repo = root / "gitclones/project"
            subprocess.run(["git", "init", "-q", repo], check=True)
            git = ["git", "-C", repo]
            subprocess.run([*git, "-c", "core.hooksPath=/dev/null", "-c", "user.name=Test", "-c", "user.email=test@example.org",
                            "commit", "-qm", "Initial", "--allow-empty"], check=True)
            stale = scratch / "stale"
            recent = scratch / "recent"
            nested = recent / "nested"
            locked = scratch / "locked"
            repo_scratch = repo / ".scratch"
            repo_scratch.mkdir()
            build = repo_scratch / "wt244-red"
            hourly = repo.parent / "hourly-issue-project-42-20261202"
            for tree in (stale, recent, nested, locked, build, hourly):
                subprocess.run([*git, "worktree", "add", "-qb", tree.name, tree], check=True)
                (tree / "untracked").write_text("scratch")
            (repo_scratch / "build-artifact").write_text("scratch")
            subprocess.run([*git, "worktree", "lock", locked], check=True)
            pytest = scratch / f"pytest-of-{pwd.getpwuid(os.getuid()).pw_name}" / "pytest-1"
            subprocess.run(["git", "init", "-q", pytest / "test_fixture/consumer"], check=True)
            old = time.time() - 2 * 86400
            standalone = scratch / "job/.lake/packages/project"
            bare = scratch / "cache/mirror"
            subprocess.run(["git", "init", "-q", standalone], check=True)
            (standalone / "untracked").write_text("scratch")
            subprocess.run(["git", "init", "-q", "--bare", bare], check=True)
            pending = scratch / "other-home/.clean-abcdefgh/files/pending"
            subprocess.run(["git", "init", "-q", "--bare", pending], check=True)
            review = scratch / "pr-review-finished"
            review.mkdir()
            for tree in (stale, recent, locked, pytest, standalone, bare, review, pending):
                for path in (*tree.rglob("*"), tree):
                    os.utime(path, (old, old))
            os.utime(recent / "untracked", None)
            env = dict(os.environ, HOME=folder, TMPDIR=str(scratch), REPO=str(project), PATH="/usr/bin:/bin")
            result = subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"],
                                    env=env, check=True, capture_output=True, text=True)
            self.assertTrue(pending.exists())
            self.assertFalse(review.exists())
            self.assertIn(f"Kept {locked} (Git worktree locked)", result.stdout)
            self.assertNotIn("Linked checkout:", result.stdout)
            self.assertNotIn("Cleared ", result.stdout)
            self.assertFalse(standalone.exists())
            self.assertFalse(bare.exists())
            self.assertFalse(repo_scratch.exists())
            self.assertFalse(hourly.exists())
            self.assertFalse(stale.exists())
            self.assertFalse(nested.exists())
            self.assertFalse(pytest.exists())
            self.assertTrue(recent.exists())
            self.assertTrue(locked.exists())
            registrations = subprocess.check_output([*git, "worktree", "list", "--porcelain"], text=True)
            self.assertNotIn(f"worktree {build}\n", registrations)
            self.assertNotIn(f"worktree {hourly}\n", registrations)
            self.assertNotIn(f"worktree {stale}\n", registrations)
            self.assertNotIn(f"worktree {nested}\n", registrations)
            self.assertIn(f"worktree {recent}\n", registrations)
            self.assertIn(f"worktree {locked}\n", registrations)
            subprocess.run([*git, "show-ref", "--verify", "refs/heads/stale"], check=True)

    def test_home_recipe_expires_unlisted_temporary_names(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            scratch = root / "tmp"
            scratch.mkdir()
            stale = scratch / "cos-challenge-AbCdEf"
            profile = scratch / "org.chromium.Chromium.live"
            served = scratch / "tmux-test"
            fresh = scratch / "cos-challenge-fresh"
            for tree in (stale, profile, served, fresh):
                tree.mkdir()
                (tree / "state").write_text("scratch")
            listener = socket.socket(socket.AF_UNIX)
            listener.bind(str(served / "default"))
            old = time.time() - 2 * 86400
            for tree in (stale, profile, served):
                for path in (*tree.iterdir(), tree):
                    os.utime(path, (old, old))
            browser = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(60)", f"--user-data-dir={profile}"])
            try:
                env = dict(os.environ, HOME=folder, TMPDIR=str(scratch), REPO=str(project), PATH="/usr/bin:/bin")
                subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"], env=env, check=True)
            finally:
                browser.kill()
                browser.wait()
                listener.close()
            self.assertFalse(stale.exists())
            self.assertTrue(profile.exists())
            self.assertTrue(served.exists())
            self.assertTrue(fresh.exists())


if __name__ == "__main__":
    unittest.main()
