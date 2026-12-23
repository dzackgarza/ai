from __future__ import annotations

import io
import json
import os
import pwd
import shutil
import socket
import subprocess
import sys
import tarfile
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

    def test_home_recipe_clears_container_owned_build(self) -> None:
        project = Path(__file__).resolve().parents[2]
        pid = Path(f"/run/user/{os.getuid()}/dockerd-rootless/child_pid").read_text().strip()
        namespace = ["nsenter", "--target", pid, "--user"]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            repo = root / "gitclones/project"
            subprocess.run(["git", "init", "-q", repo], check=True)
            build = repo / ".scratch/worktree/.lake/build"
            build.mkdir(parents=True)
            (build / "Syntax.ir").touch()
            subprocess.run([*namespace, "chown", "-R", "1001:1001", build], check=True)
            scratch = root / "tmp"
            scratch.mkdir()
            env = dict(os.environ, HOME=folder, TMPDIR=str(scratch), REPO=str(project), PATH="/usr/bin:/bin")
            try:
                subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"],
                               env=env, check=True)
                self.assertFalse(build.exists())
                self.assertEqual(list(root.glob(".clean-*")), [])
            finally:
                subprocess.run([*namespace, "chown", "-Rh", "0:0", root], check=True)

    def test_sage_cleanup(self) -> None:
        script = Path(__file__).resolve().parents[1] / "home-clean"
        docker = Path.home() / "bin/docker"
        client = [docker, "--host", f"unix:///run/user/{os.getuid()}/docker.sock"]
        image = subprocess.check_output(
            [*client, "inspect", "sage-research", "--format", "{{.Image}}"], text=True
        ).strip()
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            home = root / "home"
            archives = home / ".cache/mathlib"
            archives.mkdir(parents=True)
            warm = archives / "0123456789abcdef.ltar"
            warm.write_bytes(b"cached archive")
            downloads = root / "elan/tmp"
            downloads.mkdir(parents=True)
            stream = io.BytesIO()
            with tarfile.open(fileobj=stream, mode="w") as bundle:
                bundle.addfile(tarfile.TarInfo("lean/toolchain"))
            compressed = subprocess.check_output(["zstd", "-qc"], input=stream.getvalue())
            stale = downloads / "b8lgfuw3oq94j8y7_file"
            recent = downloads / "k8lgfuw3oq94j8y7_file"
            opened = downloads / "q8lgfuw3oq94j8y7_file"
            other = downloads / "release-notes"
            for path in (stale, recent, opened, other):
                path.write_bytes(compressed)
            scratch = root / "tmp"
            scratch.mkdir()
            metadata = scratch / "tmp.XXabc123"
            metadata.write_text(json.dumps({"dynlibs": ["/lib/" + "x" * 300], "importArts": {}}))
            old = time.time() - 2 * 86400
            for path in (stale, other, opened, metadata):
                os.utime(path, (old, old))

            repo = root / "repos/project"
            subprocess.run(["git", "init", "-q", repo], check=True)
            git = ["git", "-C", repo]
            subprocess.run([*git, "config", "maintenance.loose-objects.auto", "1"], check=True)
            content = b"unpublished research input"
            oid = subprocess.check_output([*git, "hash-object", "-w", "--stdin"], input=content).strip().decode()
            subprocess.run([*git, "hash-object", "-w", "--stdin"], input=b"second object", stdout=subprocess.DEVNULL, check=True)
            loose = repo / ".git/objects" / oid[:2] / oid[2:]
            self.assertTrue(loose.is_file())
            for tool in ("trash", "trash-empty"):
                body = Path(shutil.which(tool)).read_bytes().split(b"\n", 1)[1]
                entry = root / tool
                entry.write_bytes(b"#!/sage/.venv/bin/python\n" + body)
                entry.chmod(0o755)
            command = [
                *client, "run", "--rm", "--pull=never", "--network=none", "--read-only",
                "-v", f"{root}:/fixture", "-v", f"{root / 'repos'}:/repos",
                "-v", f"{script}:/clean:ro",
                "-v", "/usr/lib/python3/dist-packages/trashcli:/tools/trashcli:ro",
                "-e", "HOME=/fixture/home", "-e", "ELAN_HOME=/fixture/elan",
                "-e", "TMPDIR=/fixture/tmp", "-e", "PYTHONPATH=/tools",
                "-e", "PATH=/fixture:/usr/local/bin:/usr/bin:/bin", "-e", "UV_CACHE_DIR=/fixture/uv",
                "--entrypoint", "/bin/sh", image, "-c",
                'exec /sage/.venv/bin/python /clean --sage 3<"$ELAN_HOME/tmp/$1"', "sh", opened.name,
            ]
            subprocess.run(command, check=True)
            for path in (stale, metadata, loose):
                with self.subTest(removed=path.relative_to(root)):
                    self.assertFalse(path.exists())
            with self.subTest(preserved="Mathlib cache"):
                self.assertTrue(warm.is_file())
                self.assertEqual(warm.read_bytes(), b"cached archive")
            self.assertEqual(subprocess.check_output([*git, "cat-file", "blob", oid]), content)
            self.assertEqual(recent.read_bytes(), compressed)
            self.assertEqual(opened.read_bytes(), compressed)
            self.assertEqual(other.read_bytes(), compressed)


if __name__ == "__main__":
    unittest.main()
