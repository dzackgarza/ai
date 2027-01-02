"""The retirement against the real systemd user manager, which the hosted runner lacks (just test-rack)."""

import os
import subprocess
import time
import unittest
from pathlib import Path

from test_production_python import SCRIPTS, UV, Provisioned
from test_production_python import setUpModule as setUpModule
from test_production_python import tearDownModule as tearDownModule


class TestRetirementService(Provisioned):
    def setUp(self):
        super().setUp()
        self.passed(self.run_in(self.alpha, UV, "venv"))
        self.passed(self.provision())
        own = self.alpha / ".venv/bin/python"
        sleep = '-c "import time; time.sleep(600)"'
        self.unit = f"production-python-test-{os.getpid()}.service"
        self.file = Path(os.environ["XDG_RUNTIME_DIR"]) / "systemd/user" / self.unit
        self.file.parent.mkdir(parents=True, exist_ok=True)
        self.file.write_text("[Service]\nExecStart=/bin/sh -c 'if [ -x {own} ]; then exec {own} {sleep}; "
                             "else exec {host}/bin/python {sleep}; fi'\n".format(own=own, sleep=sleep, host=self.host))
        self.addCleanup(self.systemctl, "daemon-reload")
        self.addCleanup(self.file.unlink)
        self.addCleanup(self.systemctl, "stop", self.unit)
        self.systemctl("daemon-reload")
        self.systemctl("start", self.unit)

    def systemctl(self, *arguments):
        return subprocess.run(["systemctl", "--user", *arguments], check=True, capture_output=True, text=True).stdout.strip()

    def process(self):
        """The main process and its interpreter, once the shell of ExecStart has become that interpreter."""
        deadline = time.monotonic() + 10
        while True:
            pid = self.systemctl("show", "--property", "MainPID", "--value", self.unit)
            interpreter = Path(f"/proc/{pid}/cmdline").read_text().split("\0")[0]
            if interpreter.endswith("/python") or time.monotonic() > deadline:
                return pid, interpreter
            time.sleep(0.05)

    def test_a_service_is_stopped_for_the_move_and_runs_from_the_shared_environment_afterwards(self):
        before, interpreter = self.process()
        self.assertEqual(interpreter, str(self.alpha / ".venv/bin/python"))
        result = self.run_in(
            self.home, SCRIPTS / "production-python-retire", "--definition", self.definition,
            XDG_RUNTIME_DIR=os.environ["XDG_RUNTIME_DIR"],
        )
        self.assertEqual(self.passed(result), f"retired: {self.alpha / '.venv'}\n")
        self.assertEqual(self.systemctl("is-active", self.unit), "active")
        after, interpreter = self.process()
        self.assertNotEqual(after, before)
        self.assertEqual(interpreter, str(self.host / "bin/python"))


if __name__ == "__main__":
    unittest.main()
