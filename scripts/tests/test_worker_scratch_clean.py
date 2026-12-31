"""The cleanup of worker checkouts keeps what no remote has."""

import os
import shutil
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
        self.run_script()

    def run_script(self) -> None:
        env = {**os.environ, "HOME": str(self.home), "TMPDIR": str(self.temporary)}
        done = subprocess.run(["python3", SCRIPT], env=env, capture_output=True, text=True)
        self.assertEqual(done.returncode, 0, done.stderr)

    def saved(self, main: Path, checkout: Path, name: str) -> str:
        """The ref under which the main repository holds this part of a deleted checkout's work."""
        refs = subprocess.check_output(["git", "-C", main, "for-each-ref", "--format=%(refname)", "refs/rescue"], text=True)
        found = [ref for ref in refs.split() if f"-{checkout.name}/" in ref and ref.endswith("/" + name)]
        self.assertEqual(len(found), 1, (checkout.name, name, refs))
        return found[0]

    def show(self, main: Path, spec: str) -> str:
        return subprocess.check_output(["git", "-C", main, "show", spec], text=True)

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

    def test_an_abandoned_checkout_goes_once_the_main_repository_holds_its_work(self) -> None:
        main = self.clones / "first"
        (main / "tracked").write_text("published")
        self.git(main, "add", "tracked")
        self.commit(main, "Tracked file")
        self.git(main, "push", "-q", "origin", "HEAD:main")
        ahead = self.clone("hourly-ahead")
        (ahead / "tracked").write_text("committed and never pushed")
        self.git(ahead, "switch", "-qc", "fix/issue-1")
        self.git(ahead, "commit", "-qam", "Not pushed")
        changed = self.clone("hourly-changed")
        (changed / "tracked").write_text("edited and never committed")
        (changed / "draft").write_text("never added")
        stashed = self.clone("hourly-stashed")
        (stashed / "tracked").write_text("stashed")
        self.git(stashed, "stash", "push", "-q")
        paused = self.clone("hourly-paused")
        (paused / ".git/info/exclude").write_text(".specify/\n")
        run = paused / ".specify/workflows/runs/aaaa"
        run.mkdir(parents=True)
        (run / "state.json").write_text('{"status": "paused"}')
        subprocess.run(["git", "init", "-q", run / "tmp/pytest-0/fixture"], check=True)
        linked = self.clones / ".worktrees/review"
        self.git(main, "worktree", "add", "-q", "--detach", str(linked))
        (linked / "tracked").write_text("edited in a linked worktree")
        elsewhere = self.home / "elsewhere.git"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", elsewhere], check=True)
        orphan = self.clones / "hourly-orphan"
        subprocess.run(["git", "clone", "-q", elsewhere, orphan], check=True, capture_output=True)
        self.commit(orphan, "Work whose project has no repository on this machine")
        recent = self.clone("hourly-recent")
        (recent / "tracked").write_text("edited two hours ago")
        abandoned = (ahead, changed, stashed, paused, linked)
        for tree, age in [*((tree, 4 * 86400) for tree in (*abandoned, orphan)), (recent, 7200)]:
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - age, time.time() - age), follow_symlinks=False)
        self.run_script()
        for tree in abandoned:
            self.assertFalse(tree.exists(), tree.name)
        self.assertEqual(self.show(main, self.saved(main, ahead, "heads/fix/issue-1") + ":tracked"), "committed and never pushed")
        self.assertEqual(self.show(main, self.saved(main, changed, "uncommitted") + ":tracked"), "edited and never committed")
        self.assertEqual(self.show(main, self.saved(main, changed, "uncommitted") + ":draft"), "never added")
        self.assertEqual(self.show(main, self.saved(main, stashed, "stash") + ":tracked"), "stashed")
        self.assertEqual(self.show(main, self.saved(main, paused, "uncommitted") + ":.specify/workflows/runs/aaaa/state.json"),
                         '{"status": "paused"}')
        self.assertEqual(self.show(main, self.saved(main, linked, "uncommitted") + ":tracked"), "edited in a linked worktree")
        self.assertEqual((main / "tracked").read_text(), "published")
        self.assertTrue((orphan / ".git").is_dir())
        self.assertEqual((recent / "tracked").read_text(), "edited two hours ago")

    def test_an_abandoned_clone_inside_a_repository_git_directory_goes(self) -> None:
        scratch = self.clones / "first/.git/ai-review-ci"
        evidence = scratch / "test-focus/run-1/output.log"
        evidence.parent.mkdir(parents=True)
        evidence.write_text("retained test output")
        old = self.clone(str(scratch / "old-package"))
        recent = self.clone(str(scratch / "recent-package"))
        for tree, age in ((old, 4 * 86400), (scratch / "test-focus", 4 * 86400), (recent, 7200)):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - age, time.time() - age), follow_symlinks=False)
        self.run_script()
        self.assertFalse(old.exists())
        self.assertTrue((recent / ".git").is_dir())
        self.assertEqual(evidence.read_text(), "retained test output")

    def test_a_checkout_that_git_cannot_read_goes_once_its_files_are_kept(self) -> None:
        main = self.clones / "first"
        (main / "tracked").write_text("published")
        self.git(main, "add", "tracked")
        self.commit(main, "Tracked file")
        self.git(main, "push", "-q", "origin", "HEAD:main")
        scratch = main / ".git/ai-review-ci"
        copy, edited = scratch / "lost-copy", scratch / "lost-edited"
        for tree in (copy, edited):
            self.git(main, "worktree", "add", "-q", "--detach", str(tree))
            registration_that_file_sync_leaves_behind = main / ".git/worktrees" / tree.name
            shutil.rmtree(registration_that_file_sync_leaves_behind)
        (edited / "tracked").write_text("edited where Git cannot read")
        for tree in (copy, edited):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - 4 * 86400, time.time() - 4 * 86400), follow_symlinks=False)
        self.run_script()
        self.assertFalse(copy.exists())
        self.assertFalse(edited.exists())
        self.assertEqual(self.show(main, self.saved(main, edited, "files") + ":tracked"), "edited where Git cannot read")
        refs = subprocess.check_output(["git", "-C", main, "for-each-ref", "--format=%(refname)", "refs/rescue"], text=True)
        self.assertNotIn("lost-copy", refs)

    def test_a_repository_kept_only_in_dropbox_receives_its_abandoned_checkouts(self) -> None:
        origin = self.home / "second.git"
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", origin], check=True)
        main = self.home / "Dropbox/repos/second"
        subprocess.run(["git", "clone", "-q", origin, main], check=True, capture_output=True)
        self.commit(main, "Initial")
        self.git(main, "push", "-q", "origin", "HEAD:main")
        ahead = self.clones / "hourly-second"
        subprocess.run(["git", "clone", "-q", origin, ahead], check=True, capture_output=True)
        (ahead / "work").write_text("committed and never pushed")
        self.git(ahead, "add", "work")
        self.git(ahead, "commit", "-qm", "Not pushed")
        scratch = main / ".git/ai-review-ci/old-package"
        subprocess.run(["git", "clone", "-q", origin, scratch], check=True, capture_output=True)
        for tree in (ahead, scratch):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - 4 * 86400, time.time() - 4 * 86400), follow_symlinks=False)
        self.run_script()
        self.assertFalse(ahead.exists())
        self.assertFalse(scratch.exists())
        self.assertEqual(self.show(main, self.saved(main, ahead, "head") + ":work"), "committed and never pushed")

    def test_an_abandoned_checkout_under_a_worker_root_goes_whatever_its_name(self) -> None:
        state = self.home / ".local/state"
        named = [self.clone(str(state / "coordinator/transport-delivery/ai")),
                 self.clone(str(state / "coordinator/pre-dropbox-cb20ace")),
                 self.clone(str(state / "cas-dsl/review-1/runtime-1"))]
        record = state / "coordinator/stub-worker/chats/record.json"
        record.parent.mkdir(parents=True)
        record.write_text("{}")
        recent = self.clone(str(state / "coordinator/live-assignment/ai"))
        for tree, age in [*((tree, 4 * 86400) for tree in (*named, record.parent.parent)), (recent, 7200)]:
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - age, time.time() - age), follow_symlinks=False)
        self.run_script()
        for tree in named:
            self.assertFalse(tree.exists(), tree)
        self.assertEqual(record.read_text(), "{}")
        self.assertTrue((recent / ".git").is_dir())

    def test_saved_work_goes_once_the_main_branch_contains_it(self) -> None:
        main = self.clones / "first"
        (main / "tracked").write_text("published")
        self.git(main, "add", "tracked")
        self.commit(main, "Tracked file")
        self.git(main, "push", "-q", "origin", "HEAD:main")
        landed = self.clone("hourly-landed")
        (landed / "tracked").write_text("landed later")
        self.git(landed, "commit", "-qam", "Not pushed")
        lacking = self.clone("hourly-lacking")
        (lacking / "tracked").write_text("the main branch never gets this")
        self.git(lacking, "commit", "-qam", "Not pushed")
        for tree in (landed, lacking):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - 4 * 86400, time.time() - 4 * 86400), follow_symlinks=False)
        self.run_script()
        self.assertEqual(self.show(main, self.saved(main, landed, "head") + ":tracked"), "landed later")
        (main / "tracked").write_text("landed later")
        self.git(main, "commit", "-qam", "The same change as another commit")
        self.git(main, "push", "-q", "origin", "HEAD:main")
        self.run_script()
        refs = subprocess.check_output(["git", "-C", main, "for-each-ref", "--format=%(refname)", "refs/rescue"], text=True)
        self.assertNotIn("hourly-landed", refs)
        self.assertEqual(self.show(main, self.saved(main, lacking, "head") + ":tracked"), "the main branch never gets this")

    def test_a_stale_worktree_under_a_worker_root_goes_even_when_its_repository_is_not_on_the_machine(self) -> None:
        elsewhere = self.home / "volume/project"
        subprocess.run(["git", "clone", "-q", self.origin, elsewhere], check=True, capture_output=True)
        state = self.home / ".local/state"
        stale = [state / "coordinator/old-assignment/project", state / "cas-dsl/review-1/project"]
        recent = state / "coordinator/live-assignment/project"
        for tree in (*stale, recent):
            tree.parent.mkdir(parents=True)
            self.git(elsewhere, "worktree", "add", "-q", "--detach", str(tree))
            (tree / "notes").write_text("left by a worker")
        shutil.rmtree(elsewhere.parent)
        registered = state / "coordinator/done-assignment/first"
        registered.parent.mkdir(parents=True)
        self.git(self.clones / "first", "worktree", "add", "-q", "--detach", str(registered))
        for tree, age in (*((tree, 4 * 86400) for tree in (*stale, registered)), (recent, 7200)):
            for path in (*tree.rglob("*"), tree):
                os.utime(path, (time.time() - age, time.time() - age), follow_symlinks=False)
        self.run_script()
        for tree in (*stale, registered):
            self.assertFalse(tree.exists(), tree)
        self.assertEqual((recent / "notes").read_text(), "left by a worker")

    def test_a_directory_whose_git_metadata_is_half_synced_is_not_a_repository(self) -> None:
        half = self.home / "Dropbox/repos/half-synced/.git"
        (half / "objects").mkdir(parents=True)
        (half / "refs").mkdir()
        (half / "config").write_text("[core]\n\trepositoryformatversion = 0\n")
        self.run_script()
        self.assertTrue((half / "objects").is_dir())


if __name__ == "__main__":
    unittest.main()
