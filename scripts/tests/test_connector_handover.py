import fcntl
import json
import os
import shlex
import shutil
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "scripts/speckit-flow"


class ConnectorHandoverTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="connector handover-")
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.connector = root / "chat-on-steroid"
        self.connector.symlink_to(shutil.which("bash"))
        self.work = root / "work"
        subprocess.run(["git", "init", "-q", str(self.work)], check=True)
        (self.work / ".specify").mkdir()
        (self.work / ".specify/integration.json").write_text(json.dumps({
            "version": "1.4.4", "integration_state_schema": 1, "installed_integrations": ["claude"],
            "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
            "integration": "claude", "default_integration": "claude",
        }))
        self.env = {
            name: value for name, value in os.environ.items()
            if not name.startswith(("SPECKIT_", "GIT_"))
        } | {"SPECIFY_INIT_DIR": str(self.work)}
        self.package("chat-on-steroids")
        started = self.flow("start", "--workflow", "systemic-investigation", "connector handover fixture")
        self.assertEqual(started.returncode, 0, started.stdout + started.stderr)
        self.gate = json.loads(started.stdout)
        self.run_id = self.gate["run_id"]
        directory = self.work / ".specify/workflows/runs" / self.run_id
        self.service = directory / "service"
        (directory / "request.md").write_text("Prove the handover of a connector command.\n")
        (directory / "intake.json").write_text(json.dumps({
            "behavior": "fixture behavior", "symptom": "fixture symptom", "operation": ["speckit-flow", "advance"],
            "environment": "disposable checkout", "starting_revision": "a" * 40, "ownership": "fixture owner",
            "evidence": ["fixture evidence"],
            "reproduction": {"kind": "reproduced", "locator": "fixture evidence"},
        }))

    def package(self, name):
        (self.work / "package.json").write_text(json.dumps({"name": name}))

    def flow(self, *args):
        return subprocess.run([str(FLOW), *args], cwd=self.work, env=self.env, capture_output=True, text=True, timeout=40)

    def hosted(self, *args):
        return subprocess.Popen(
            [str(self.connector), "-c", shlex.join([str(FLOW), *args]) + "; exit $?"],
            cwd=self.work, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True, start_new_session=True,
        )

    def record(self, kind):
        (path,) = self.service.glob(f"*.{kind}")
        return path.read_text()

    def wait_for(self, condition):
        deadline = time.monotonic() + 20
        while not condition():
            self.assertLess(time.monotonic(), deadline)
            time.sleep(0.05)

    def active(self):
        return subprocess.run(
            ["systemctl", "--user", "is-active", "--quiet", f"speckit-flow-{self.run_id}-*"], check=False,
        ).returncode == 0

    def test_attached_client_returns_the_result_of_the_service(self):
        client = self.hosted("advance", self.run_id, self.gate["occurrence_id"], "recorded")
        out, err = client.communicate(timeout=40)
        self.assertEqual(client.returncode, 0, out + err)
        self.assertIn("isolate-root-cause", json.loads(out)["gate"]["step_id"])
        self.assertEqual((self.record("out"), self.record("err"), self.record("status")), (out, err, "0\n"))

    def test_refused_transition_returns_its_error_and_status(self):
        client = self.hosted("advance", self.run_id, self.gate["occurrence_id"], "no-such-result")
        out, err = client.communicate(timeout=40)
        self.assertEqual(client.returncode, 1, out + err)
        self.assertIn("Invalid result; expected one of ['recorded', 'prepare_focused', 'not_done', 'reject'].", err)
        self.assertEqual((self.record("out"), self.record("err"), self.record("status")), (out, err, "1\n"))
        self.assertEqual(json.loads(self.flow("next", self.run_id).stdout)["occurrence_id"], self.gate["occurrence_id"])

    def test_service_completes_after_its_client_is_killed(self):
        with (self.work / ".specify/workflows/.owner-sdd.lock").open("a") as held:
            fcntl.flock(held, fcntl.LOCK_EX)
            client = self.hosted("advance", self.run_id, self.gate["occurrence_id"], "recorded")
            self.wait_for(self.active)
            os.killpg(client.pid, signal.SIGKILL)
            client.communicate(timeout=10)
            self.assertTrue(self.active())
            self.assertEqual(list(self.service.glob("*.status")), [])
        self.wait_for(lambda: list(self.service.glob("*.status")) and self.record("status"))
        self.assertEqual(self.record("status"), "0\n", self.record("err"))
        self.assertIn("isolate-root-cause", json.loads(self.record("out"))["gate"]["step_id"])
        self.assertIn("isolate-root-cause", json.loads(self.flow("next", self.run_id).stdout)["gate"]["step_id"])

    def test_external_terminal_and_other_repository_run_directly(self):
        direct = self.flow("advance", self.run_id, self.gate["occurrence_id"], "recorded")
        self.assertEqual(direct.returncode, 0, direct.stdout + direct.stderr)
        self.package("another-repository")
        client = self.hosted("advance", self.run_id, json.loads(direct.stdout)["occurrence_id"], "no-such-result")
        out, err = client.communicate(timeout=40)
        self.assertEqual(client.returncode, 1, out + err)
        self.assertIn("Invalid result", err)
        self.assertFalse(self.service.exists())


if __name__ == "__main__":
    unittest.main(verbosity=2)
