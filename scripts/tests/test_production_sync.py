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
cp .lake/build/bin/flow .lake/build/bin/flow-fixture
"""


class ProductionSyncTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="production-sync-test-")))
        self.env = {key: value for key, value in os.environ.items() if not key.startswith("GIT_")}
        self.env.pop("AI_PRODUCTION_CHECKOUT", None)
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

    def test_a_unit_that_another_merge_changed_is_reloaded(self):
        """Only systemd is replaced: it says that a loaded unit is older than its file."""
        fake = self.home / "bin/systemctl"
        fake.write_text('#!/bin/sh\necho "$*" >> "$HOME/systemctl"\ncase "$*" in *show*) echo NeedDaemonReload=yes;; esac\n')
        fake.chmod(0o755)
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("--user daemon-reload", (self.home / "systemctl").read_text().splitlines())

    def test_host_local_release_updates_without_touching_the_development_tree(self):
        local = self.home / "release"
        self.git(self.home, "clone", "-q", self.origin, local)
        self.env["AI_PRODUCTION_CHECKOUT"] = str(local)
        self.publish("current")
        result = self.sync()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((local / "spec-kit/workflows/formal/.lake/build/bin/flow").read_text(), "current")
        self.assertFalse(self.flow.exists())

    def test_worker_runtime_follows_the_published_lock(self):
        clerk = self.origin / "spec-kit/workflows/clerk"
        clerk.mkdir(parents=True)
        (clerk / "task_gateway.mjs").touch()
        (clerk / "package.json").write_text("{}")
        (clerk / "bun.lock").write_text("one")
        bun = self.home / "bin/bun"
        bun.write_text("""#!/bin/sh
set -eu
test "$1 $2 $4 $5" = "install --cwd --frozen-lockfile --ignore-scripts"
cd "$3"
cat bun.lock >> "$HOME/installs"
mkdir -p node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox
touch node_modules/@anthropic-ai/sandbox-runtime/dist/sandbox/mitm-leaf.js
""")
        bun.chmod(0o755)
        self.publish("current")
        for lock in ("one", "one", "two"):
            if lock == "two":
                (clerk / "bun.lock").write_text(lock)
                self.commit(self.origin)
            result = self.sync()
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "installs").read_text(), "onetwo")

    def test_sync_leaves_a_work_branch_alone(self):
        checkout = self.home / "Dropbox/repos/ai"
        self.git(checkout, "switch", "-c", "work")
        self.publish("new")
        self.assertNotEqual(self.sync().returncode, 0)
        self.assertFalse(self.flow.exists())

    def test_local_sources_cannot_be_recorded_as_the_published_build(self):
        self.publish("first")
        self.assertEqual(self.sync().returncode, 0)
        source = self.flow.parents[3] / "source.lean"
        source.write_text("local")
        self.flow.unlink()
        self.assertNotEqual(self.sync().returncode, 0)
        self.assertEqual(source.read_text(), "local")
        self.assertEqual(self.builds(), 1)

    def test_offline_recovery_still_reports_the_fetch_failure(self):
        self.publish("current")
        self.assertEqual(self.sync().returncode, 0)
        self.origin.rename(self.origin.with_name("offline"))
        self.flow.write_text("expired")
        result = self.sync()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("fetch failed", result.stderr)
        self.assertEqual(self.flow.read_text(), "current")

    def test_sync_applies_the_published_cli_pin_once(self):
        pin = "a" * 40
        (self.origin / "justfile").write_text(f'specify_cli_release := "{pin}"\n')
        self.publish("first")
        uv = self.home / "bin/uv"
        uv.write_text("""#!/bin/bash
set -eu
if [[ $* = "tool dir" ]]; then echo "$HOME/tools"; exit; fi
echo "$*" >> "$HOME/installs"
mkdir -p "$HOME/tools/specify-cli"
source=${!#}
printf 'rev=%s"\\n' "${source##*@}" > "$HOME/tools/specify-cli/uv-receipt.toml"
""")
        uv.chmod(0o755)
        for _ in range(2):
            done = self.sync()
            self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual((self.home / "installs").read_text().splitlines(), [
            f"tool install --force specify-cli --from git+https://github.com/dzackgarza/spec-kit.git@{pin}"
        ])

    def test_structured_install_retries_until_the_installed_command_works(self):
        structured = self.origin / "spec-kit/structured"
        structured.mkdir(parents=True)
        (structured / "pyproject.toml").write_text("")
        uv = self.home / "bin/uv"
        uv.write_text("""#!/bin/bash
set -eu
test "$*" = "tool install --force $HOME/Dropbox/repos/ai/spec-kit/structured"
echo install >> "$HOME/installs"
mkdir -p "$HOME/.local/bin"
cp "$HOME/command" "$HOME/.local/bin/speckit"
chmod +x "$HOME/.local/bin/speckit"
""")
        uv.chmod(0o755)
        command = self.home / "command"
        command.write_text("#!/bin/sh\nexit 1\n")
        self.publish("first")
        self.assertNotEqual(self.sync().returncode, 0)
        command.write_text('#!/bin/sh\ntest "$1" = --help\n')
        for _ in range(2):
            result = self.sync()
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual((self.home / "installs").read_text().splitlines(), ["install", "install"])

    def test_replacing_an_executable_does_not_leave_a_stale_install(self):
        self.publish("current")
        self.assertEqual(self.sync().returncode, 0)
        for name in ("flow", "flow-fixture"):
            binary = self.flow.with_name(name)
            original = binary.stat()
            binary.write_text("expired")
            os.utime(binary, ns=(original.st_atime_ns, original.st_mtime_ns))
            result = self.sync()
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(binary.read_text(), "current")
        self.assertEqual(self.builds(), 1)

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
