import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class ReclaimTest(unittest.TestCase):
    def test_reclaim_removes_only_worktrees_that_are_clean_pushed_and_have_no_open_run(self):
        with tempfile.TemporaryDirectory(prefix="reclaim-test-") as temp:
            home = Path(temp)
            shared = home / "ai"
            source = Path(__file__).resolve().parents[2]
            workspace = home / "project"
            (shared / "scripts").mkdir(parents=True)
            (shared / "spec-kit/workflows").mkdir(parents=True)
            runner = shared / "scripts/speckit-flow"
            for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
                shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
            shutil.copy2(source / "spec-kit/workflows/openmath-orchestrator.yml", shared / "spec-kit/workflows")
            env = {**os.environ, "HOME": str(home), "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}

            def command(*args, cwd=workspace, variables=env):
                result = subprocess.run(list(map(str, args)), cwd=cwd, env=variables, capture_output=True, text=True, timeout=60)
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                return result

            def git(*args, cwd=workspace):
                return command("git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", *args, cwd=cwd)

            workspace.mkdir()
            git("init", "-q", "--bare", "-b", "main", home / "remote.git", cwd=home)
            git("init", "-q", "-b", "main")
            (workspace / ".gitignore").write_text(".specify/workflows/runs/\n")
            (workspace / ".specify/memory").mkdir(parents=True)
            (workspace / ".specify/memory/constitution.md").write_text("Follow the approved task order.\n")
            (workspace / ".specify/integration.json").write_text(json.dumps({
                "version": "1.4.4", "integration_state_schema": 1,
                "installed_integrations": ["claude"],
                "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
                "integration": "claude", "default_integration": "claude",
            }))
            git("add", ".")
            git("commit", "-q", "-m", "base")
            git("remote", "add", "origin", home / "remote.git")
            git("push", "-q", "-u", "origin", "main")
            for name in ("delivered", "dirty", "unpushed", "running", "locked"):
                git("worktree", "add", "-q", "-b", name, home / name)
            git("worktree", "lock", home / "locked")
            (home / "dirty/note.txt").write_text("not committed\n")
            (home / "unpushed/work.txt").write_text("committed, on no remote branch\n")
            git("add", ".", cwd=home / "unpushed")
            git("commit", "-q", "-m", "local work", cwd=home / "unpushed")
            cycle = json.loads(command(
                runner, "start", "--workflow", "openmath-orchestrator", "cycle:reclaim",
                cwd=home / "running", variables={**env, "SPECIFY_INIT_DIR": str(home / "running")},
            ).stdout)

            report = json.loads(command(runner, "reclaim").stdout)

            self.assertEqual(report["removed"], [str(home / "delivered")], report)
            self.assertEqual(
                {Path(entry["path"]).name: entry["reason"] for entry in report["kept"]},
                {
                    "dirty": "it has uncommitted or untracked files",
                    "unpushed": "its HEAD is on no remote branch",
                    "running": f"run {cycle['run_id']} is paused",
                    "locked": f"fatal: cannot remove a locked working tree;\nuse 'remove -f -f' to override or unlock first",
                },
                report,
            )
            self.assertFalse((home / "delivered").exists())
            self.assertEqual((home / "unpushed/work.txt").read_text(), "committed, on no remote branch\n")
            self.assertEqual((home / "dirty/note.txt").read_text(), "not committed\n")
            self.assertEqual(json.loads((workspace / ".specify/workflows/reclaim.json").read_text()), report)
            self.assertEqual(git("status", "--porcelain").stdout, "")


if __name__ == "__main__":
    unittest.main()
