import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path


class CoordinationFulfilmentTest(unittest.TestCase):
    """A fulfilled coordination verdict counts only with authoritative state (ai#145)."""

    def setUp(self):
        home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="coordinate-workstream-test-")))
        shared = home / "ai"
        source = Path(__file__).resolve().parents[2]
        self.workspace = home / "project"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        shutil.copy2(source / "spec-kit/workflows/coordinate-workstream.yml", shared / "spec-kit/workflows")
        binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
        binary.parent.mkdir(parents=True)
        binary.symlink_to(source / "spec-kit/workflows/formal/.lake/build/bin/flow")
        shutil.copy2(source / "spec-kit/workflows/formal/manifest.json", shared / "spec-kit/workflows/formal")
        (self.workspace / ".specify/memory").mkdir(parents=True)
        (self.workspace / ".specify/memory/constitution.md").write_text("Follow the approved task order.\n")
        (self.workspace / ".specify/integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        watch = home / "coordinator/scripts/commitment-watch"
        watch.parent.mkdir(parents=True)
        report = "Commitment watch last checked 2026-12-16T12:00:00Z (0m ago).\nOpen commitments:\nRecorded drops:\nDriverless commissions now:\n\n"
        watch.write_text(f"import json\nprint(json.dumps({{'report': {report!r}}}))\n")
        host = home / "bin/hostname"
        host.parent.mkdir()
        host.write_text("#!/bin/sh\necho racknerd-dd7c4e1\n")
        host.chmod(0o755)
        self.env = {
            **os.environ,
            "HOME": str(home),
            "PATH": f"{host.parent}{os.pathsep}{os.environ['PATH']}",
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null",
            "SPECIFY_INIT_DIR": str(self.workspace),
            "GIT_AUTHOR_NAME": "Fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "Fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        for name in ("GIT_INDEX_FILE", "SPECKIT_GIT_RUN", "SPECKIT_GIT_STEP", "SPECKIT_COMMIT_MESSAGE_FILE"):
            self.env.pop(name, None)
        self.command("git", "init", "-q", "-b", "main")
        self.hosted = home / "hosted.git"
        self.command("git", "init", "-q", "--bare", "-b", "main", self.hosted)
        self.command("git", "remote", "add", "origin", self.hosted)
        self.runs = self.workspace / ".specify/workflows/runs"

    def command(self, *args, ok=True):
        result = subprocess.run(
            list(map(str, args)), cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=120
        )
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def advance(self, state, result):
        work = self.runs / state["run_id"] / "work.md"
        body = [line for line in work.read_text().splitlines() if not line.startswith(("Occurrence: ", "Outcome: "))]
        work.write_text("\n".join([f"Occurrence: {state['occurrence_id']}", f"Outcome: {result}", *body]) + "\n")
        return json.loads(self.command(self.runner, "advance", state["run_id"], state["occurrence_id"], result).stdout)

    def commit(self, name):
        (self.workspace / name).write_text(name + "\n")
        self.command("git", "add", name)
        self.command("git", "commit", "-q", "-m", name)
        return self.command("git", "rev-parse", "HEAD").stdout.strip()

    def owner_run(self, run_id, status):
        directory = self.runs / run_id
        directory.mkdir(parents=True)
        (directory / "state.json").write_text(
            json.dumps(
                {
                    "run_id": run_id,
                    "workflow_id": "owner-sdd",
                    "status": status,
                    "current_step_id": None,
                    "created_at": "2026-12-16T00:00:00+00:00",
                    "inputs": {"work_unit": "fixture owner " + run_id},
                    "step_results": {},
                }
            )
        )
        return directory

    def to_verify(self, state):
        self.assertIn("act", state["current_step_id"].split(":"), state)
        state = self.advance(state, "acted")
        self.assertIn("verify", state["current_step_id"].split(":"), state)
        return state

    def test_fulfilled_requires_authoritative_state(self):
        state = json.loads(
            self.command(self.runner, "start", "--workflow", "coordinate-workstream", "fixture coordination").stdout
        )
        run = self.runs / state["run_id"]
        (run / "request.md").write_text("Deliver the fixture result.\n")
        (run / "work.md").write_text("Deliverable: the fixture result.\n")
        self.assertEqual(state["current_step_id"], "ground", state)
        state = self.to_verify(self.advance(state, "one_off"))

        state = self.advance(state, "fulfilled")
        self.assertEqual(state["status"], "paused", state)
        self.assertIn("act", state["current_step_id"].split(":"), state)
        self.assertIn("work.md has no Evidence line", state["gate"]["message"], state["gate"])

        worker = self.owner_run("aaaa1111", "paused")
        (worker / "report.md").write_text("All tasks are complete and published.\n")
        (worker / "delivery.json").write_text(json.dumps({"outcome": "delivered"}) + "\n")
        local = self.commit("local.txt")
        with (run / "work.md").open("a") as work:
            work.write(f"Evidence output {worker / 'report.md'}\n")
            work.write(f"Evidence output {worker / 'delivery.json'}\n")
            work.write(f"Evidence run {worker / 'state.json'}\n")
            work.write(f"Evidence commit {self.workspace} {local}\n")
            work.write(f"Evidence output {run / 'work.md'}\n")
        state = self.advance(self.to_verify(state), "fulfilled")
        self.assertEqual(state["status"], "paused", state)
        message = state["gate"]["message"]
        self.assertIn("act", state["current_step_id"].split(":"), state)
        self.assertIn("report.md is not raw output", message)
        self.assertIn("delivery.json is not raw output", message)
        self.assertIn("is not the state of a completed run", message)
        self.assertIn(f"{local} is not on refs/remotes/origin/main", message)
        self.assertIn("is not in another native run", message)

        self.command("git", "push", "-q", "origin", "main")
        published = self.commit("published.txt")
        self.command("git", "push", "-q", "origin", "main")
        owner = self.owner_run("bbbb2222", "completed")
        (owner / "check.stdout").write_text("12 passed\n")
        (run / "work.md").write_text(
            "Deliverable: the fixture result.\n"
            f"Evidence commit {self.workspace} {local}\n"
            f"Evidence commit {self.workspace} {published}\n"
            f"Evidence run {owner / 'state.json'}\n"
            f"Evidence output {owner / 'check.stdout'}\n"
        )
        state = self.advance(self.to_verify(state), "fulfilled")
        self.assertEqual(state["status"], "completed", state)
        record = json.loads((run / "state.json").read_text())
        check = record["step_results"]["check-fulfilled"]["output"]["data"]
        self.assertTrue(check["established"], check)
        self.assertEqual(len(check["evidence"]), 4, check)


if __name__ == "__main__":
    unittest.main()
