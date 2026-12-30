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
    def test_download_cleanup_keeps_installed_and_recent_tools(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            temp = root / "tmp"
            temp.mkdir()
            cache = root / ".bun/install/cache/@example"
            packages = []
            for name in ("cold", "installed", "recent"):
                package = cache / f"{name}@1.2.3@@@1"
                package.mkdir(parents=True)
                (package / "package.json").touch()
                with (package / "cli").open("wb") as binary:
                    binary.truncate(40 * 1024**2)
                (cache / name).mkdir()
                (cache / name / "1.2.3@@@1").symlink_to(package)
                packages.append(package)
            (root / "installed").hardlink_to(packages[1] / "cli")
            gradle = root / ".gradle"
            jdk = gradle / "jdks/example"
            (jdk / "bin").mkdir(parents=True)
            (jdk / ".ready").touch()
            (jdk / "bin/java").touch()
            dist = gradle / "wrapper/dists/gradle-9.9-bin"
            (dist / "hash/gradle-9.9/bin").mkdir(parents=True)
            (dist / "hash/gradle-9.9/bin/gradle").touch()
            (dist / "hash/gradle-9.9-bin.zip.ok").touch()
            old = time.time() - 21 * 86400
            for item in root.rglob("*"):
                os.utime(item, (old, old), follow_symlinks=False)
            for item in (packages[2] / "cli", jdk / "bin/java"):
                os.utime(item, (time.time(), old))
            env = dict(os.environ, HOME=folder, TMPDIR=str(temp), REPO=str(project), PATH="/usr/bin:/bin")
            subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"], env=env, check=True)
            self.assertFalse(packages[0].exists())
            self.assertFalse((cache / "cold/1.2.3@@@1").is_symlink())
            self.assertTrue((cache / "installed/1.2.3@@@1/cli").samefile(root / "installed"))
            self.assertTrue((packages[2] / "cli").exists())
            self.assertFalse(dist.exists())
            self.assertTrue((jdk / "bin/java").exists())

    def test_successful_android_build_releases_cold_tools_and_keeps_source(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            build = root / ".local/share/omalauncher-build"
            source = build / "src"
            source.mkdir(parents=True)
            (source / "work").write_text("local edit")
            (build / "build.log").write_text("BUILD SUCCESSFUL in 5s\n")
            sdk = build / "sdk"
            (sdk / "platform-tools").mkdir(parents=True)
            (sdk / "platform-tools/adb").touch()
            (sdk / "ndk").mkdir()
            java = build / "jdk17/bin/java"
            java.parent.mkdir(parents=True)
            java.touch()
            old = time.time() - 10 * 86400
            for path in build.rglob("*"):
                if path != java:
                    os.utime(path, (old, old))
            temp = root / "tmp"
            temp.mkdir()
            env = dict(os.environ, HOME=folder, TMPDIR=str(temp), REPO=str(project), PATH="/usr/bin:/bin")
            subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"], env=env, check=True)
            self.assertFalse(sdk.exists())
            self.assertTrue(java.exists())
            self.assertEqual((source / "work").read_text(), "local edit")

    def test_daily_cleanup_finds_unlinked_repositories_and_preserves_work(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            repo = root / "Dropbox/repos/example"
            clones = root / "gitclones"
            clones.mkdir()
            (clones / "detached").symlink_to(root / "removed-volume")
            scratch = repo / ".scratch"
            scratch.mkdir(parents=True)
            subprocess.run(["git", "init", "-q", repo], check=True)
            (scratch / "tracked").write_text("input")
            subprocess.run(["git", "-C", repo, "add", ".scratch/tracked"], check=True)
            (repo / ".gitignore").write_text(".scratch/\n.tmp/\n")
            abandoned = repo / ".tmp/result"
            abandoned.parent.mkdir()
            abandoned.touch()
            stale = scratch / "abandoned"
            stale.mkdir()
            (stale / "artifact").write_text("old")
            recent = scratch / "live"
            recent.write_text("recent")
            checkout = scratch / "checkout"
            subprocess.run(["git", "init", "-q", checkout], check=True)
            (checkout / "local").write_text("work")
            old = time.time() - 2 * 86400
            os.utime(abandoned, (old, old))
            for item in scratch.rglob("*"):
                if item != recent:
                    os.utime(item, (old, old))
            temp = root / "tmp"
            temp.mkdir()
            env = dict(os.environ, HOME=folder, TMPDIR=str(temp), REPO=str(project), PATH="/usr/bin:/bin")
            subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"], env=env, check=True)
            self.assertFalse(stale.exists())
            self.assertFalse(abandoned.exists())
            self.assertTrue((clones / "detached").is_symlink())
            self.assertEqual((checkout / "local").read_text(), "work")
            self.assertEqual((scratch / "tracked").read_text(), "input")
            self.assertEqual(recent.read_text(), "recent")

    def test_daily_cleanup_purges_cold_build_output_and_keeps_what_is_in_service(self) -> None:
        project = Path(__file__).resolve().parents[2]
        with tempfile.TemporaryDirectory() as folder:
            root = Path(folder)
            repo = root / "gitclones/app"
            busy = root / "gitclones/busy"
            for checkout in (repo, busy):
                subprocess.run(["git", "init", "-q", checkout], check=True)
                (checkout / ".gitignore").write_text(
                    "target/\nnode_modules/\n.venv/\n.lake/\nrelease/\n.specify/workflows/runs/\n")
            (repo / "src").mkdir()
            (repo / "src/main.rs").write_text("fn main() {}\n")

            def cargo(base: Path) -> Path:
                (base / "target/debug").mkdir(parents=True)
                (base / "Cargo.toml").write_text("[package]\n")
                (base / "target/CACHEDIR.TAG").write_bytes(b"Signature: 8a477f597d28d172789f06886806bc55\n")
                (base / "target/debug/app").write_text("binary")
                return base / "target"

            def node(base: Path) -> Path:
                (base / "node_modules/package").mkdir(parents=True)
                (base / "package.json").write_text("{}\n")
                (base / "bun.lock").write_text("{}\n")
                (base / "node_modules/package/index.js").write_text("module.exports = 1\n")
                return base / "node_modules"

            def venv(base: Path) -> Path:
                (base / ".venv/bin").mkdir(parents=True)
                (base / "uv.lock").write_text("version = 1\n")
                (base / ".venv/pyvenv.cfg").write_text("home = /usr/bin\nuv = 0.9.0\n")
                (base / ".venv/bin/tool").write_text("#!/bin/sh\n")
                return base / ".venv"

            cold_target = cargo(repo)
            cold_modules = node(repo)
            cold_venv = venv(repo)
            formal = repo / "formal"
            (formal / ".lake/build/lib").mkdir(parents=True)
            (formal / "lakefile.toml").write_text('name = "formal"\n')
            (formal / "lake-manifest.json").write_text("{}\n")
            (formal / ".lake/build/lib/Formal.olean").write_text("olean")
            release = repo / "release"
            (release / "linux-unpacked").mkdir(parents=True)
            (release / "builder-effective-config.yaml").write_text("directories:\n  output: release\n")
            (release / "linux-unpacked/app").write_text("binary")
            run_target = cargo(repo / ".specify/workflows/runs/r1/t1")
            unlocked = node(repo / "tool")
            (repo / "tool/bun.lock").unlink()
            warm = node(repo / "web")
            read = node(repo / "lint")
            served = venv(busy / "svc")
            daemon = node(busy / "daemon")
            live = cargo(busy / "live")
            workspace = node(busy)
            vendored = node(repo / "vendored")
            subprocess.run(["git", "-C", repo, "add", "-f", "vendored/node_modules/package/index.js"], check=True)

            commands = root / ".local/bin"
            commands.mkdir(parents=True)
            (commands / "tool").symlink_to(served / "bin/tool")
            units = root / ".config/systemd/user"
            units.mkdir(parents=True)
            (units / "daemon.service").write_text(
                "[Service]\nWorkingDirectory=%h/gitclones/busy/daemon\nExecStart=/usr/bin/bun run start\n")

            old = time.time() - 10 * 86400
            for checkout in (repo, busy):
                for path in (*checkout.rglob("*"), checkout):
                    if ".git" not in path.relative_to(checkout).parts[:1]:
                        os.utime(path, (old, old), follow_symlinks=False)
            os.utime(warm / "package/index.js", (old, time.time()))
            os.utime(read / "package/index.js", (time.time(), old))
            temp = root / "tmp"
            temp.mkdir()
            worker = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(120)"], cwd=live.parent)
            try:
                env = dict(os.environ, HOME=folder, TMPDIR=str(temp), REPO=str(project), PATH="/usr/bin:/bin")
                subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"], env=env, check=True)
            finally:
                worker.kill()
                worker.wait()

            for purged in (cold_target, cold_modules, cold_venv, formal / ".lake", release, run_target):
                self.assertFalse(purged.exists(), purged)
            for manifest in ("Cargo.toml", "package.json", "bun.lock", "uv.lock", "formal/lake-manifest.json"):
                self.assertTrue((repo / manifest).is_file(), manifest)
            self.assertEqual((repo / "src/main.rs").read_text(), "fn main() {}\n")
            self.assertTrue((unlocked / "package/index.js").is_file())
            self.assertTrue((warm / "package/index.js").is_file())
            self.assertTrue((vendored / "package/index.js").is_file())
            for used in (served, daemon, live, workspace, read):
                self.assertTrue(used.is_dir(), used)
                self.assertGreater((used / ".in-use").stat().st_mtime, time.time() - 3600, used)
            for unused in (unlocked, warm, vendored):
                self.assertFalse((unused / ".in-use").exists(), unused)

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
            fixture = scratch / "tmpabcdefgh/tmp/fixture"
            subprocess.run(["git", "init", "-q", fixture], check=True)
            review = scratch / "pr-review-finished"
            review.mkdir()
            for tree in (stale, recent, locked, pytest, standalone, bare, review, pending, fixture):
                for path in (*tree.rglob("*"), tree):
                    os.utime(path, (old, old))
            os.utime(recent / "untracked", None)
            env = dict(os.environ, HOME=folder, TMPDIR=str(scratch), REPO=str(project), PATH="/usr/bin:/bin")
            result = subprocess.run([shutil.which("just"), "-f", project / "home-justfile", "clean"],
                                    env=env, check=True, capture_output=True, text=True)
            self.assertTrue(pending.exists())
            self.assertTrue((fixture / ".git").exists())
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
