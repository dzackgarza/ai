from __future__ import annotations

import json
import os
import shlex
import shutil
import signal
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path

HOOKS = Path(__file__).resolve().parents[2] / "hooks"
SECONDS = 3
BUILD_SECONDS = 8
COMMANDS = {
    "sleep": "echo started; sleep 31.1",
    "loop": "while :; do :; done",
    "children": "sleep 32.1 & (sleep 32.2; echo late) & sleep 32.3",
    "ignored": "trap '' TERM; while :; do sleep 0.2; done",
    "orphan": "nohup sleep 33.1 >/dev/null 2>&1 &",
    "detached": "setsid sleep 34.1 >/dev/null 2>&1 &",
    "finished": "echo out; echo err >&2; sleep 1; exit 7",
    "build": "{script} build lake update",
    "long_build": "LAKE_SECONDS=35.1 {script} build lake update",
    "after_build": "LAKE_SECONDS=4 {script} build lake update; sleep 36.1",
    "refused_build": "{script} build sleep 37.1",
}
LAKE = '#!/bin/sh\nsleep "${LAKE_SECONDS:-5}"\necho built\nexit 3\n'


def running(argument: str) -> bool:
    return subprocess.run(["pgrep", "-f", f"^sleep {argument}$"], capture_output=True).returncode == 0


class CommandLimitTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        directory = tempfile.TemporaryDirectory()
        cls.addClassCleanup(directory.cleanup)
        cls.root = Path(directory.name).resolve()
        cls.script = cls.root / "command-limit.py"
        shutil.copy(HOOKS / "command-limit.py", cls.script)
        rules = json.loads((HOOKS / "command-limit.json").read_text())
        cls.rules = rules | {"seconds": SECONDS, "build_seconds": BUILD_SECONDS}
        (cls.root / "command-limit.json").write_text(json.dumps(cls.rules))
        lake = cls.root / "lake"
        lake.write_text(LAKE)
        lake.chmod(0o755)
        cls.environment = os.environ | {"CLAUDE_PID": str(os.getpid()), "PATH": f"{cls.root}:{os.environ['PATH']}"}
        plugin = json.loads((HOOKS / ".claude-plugin" / "plugin.json").read_text())
        hook = plugin["hooks"]["SessionStart"][0]["hooks"][0]["command"]
        for start in (hook, shlex.join([sys.executable, str(cls.script)])):
            subprocess.run(
                ["bash", "-c", start],
                env=cls.environment | {"CLAUDE_PLUGIN_ROOT": str(cls.root)},
                check=True,
                timeout=5,
            )
        cls.started = time.monotonic()
        cls.shells = {name: cls.shell(name, command) for name, command in COMMANDS.items()}

    @classmethod
    def shell(cls, name: str, command: str) -> subprocess.Popen:
        with (cls.root / f"{name}.log").open("w") as output:
            return subprocess.Popen(
                ["bash", "-c", command.format(script=cls.script)],
                stdin=subprocess.DEVNULL,
                stdout=output,
                stderr=output,
                env=cls.environment,
                start_new_session=True,
            )

    def result(self, name: str) -> tuple[int, str, float]:
        code = self.shells[name].wait(timeout=20)
        return code, (self.root / f"{name}.log").read_text(), time.monotonic() - self.started

    def assert_ended(self, name: str, seconds: int = SECONDS) -> str:
        code, output, _ = self.result(name)
        self.assertIn(code, (-signal.SIGTERM, -signal.SIGKILL, 128 + signal.SIGTERM))
        self.assertIn(self.rules["limit_reached"].format(seconds=seconds, script=self.script), output)
        return output

    def test_a_sleeping_command_is_ended_and_the_agent_is_told(self) -> None:
        self.assertTrue(self.assert_ended("sleep").startswith("started\n"))
        self.assertFalse(running("31.1"))

    def test_a_busy_shell_is_ended(self) -> None:
        self.assert_ended("loop")

    def test_every_child_is_ended(self) -> None:
        self.assertNotIn("late", self.assert_ended("children"))
        self.assertFalse(any(map(running, ("32.1", "32.2", "32.3"))))

    def test_a_command_that_ignores_the_first_signal_is_ended(self) -> None:
        self.assert_ended("ignored")

    def test_a_background_child_of_a_finished_shell_is_ended(self) -> None:
        self.assertEqual(self.result("orphan")[0], 0)
        self.assert_gone("33.1")

    @unittest.skipUnless(os.environ.get("CLAUDE_CODE_REMOTE") == "true", "detached sessions are limited in cloud containers")
    def test_a_detached_command_is_ended_in_a_cloud_container(self) -> None:
        self.assertEqual(self.result("detached")[0], 0)
        self.assert_gone("34.1")

    def assert_gone(self, argument: str) -> None:
        self.assertTrue(time.monotonic() - self.started > SECONDS or running(argument))
        while running(argument):
            self.assertLess(time.monotonic() - self.started, 20)
            time.sleep(0.2)

    def test_a_command_that_finishes_in_time_is_unchanged(self) -> None:
        self.assertEqual(self.result("finished")[:2], (7, "out\nerr\n"))

    def test_a_declared_build_outlives_the_command_limit(self) -> None:
        self.assertEqual(self.result("build")[:2], (3, "built\n"))

    def test_a_declared_build_has_its_own_limit(self) -> None:
        self.assertNotIn("built", self.assert_ended("long_build", BUILD_SECONDS))
        self.assertFalse(running("35.1"))

    def test_the_build_limit_ends_with_the_build(self) -> None:
        self.assertIn("built", self.assert_ended("after_build"))
        self.assertFalse(running("36.1"))

    def test_the_build_route_refuses_other_commands(self) -> None:
        code, output, _ = self.result("refused_build")
        self.assertEqual(code, 1)
        self.assertIn("lake exe cache get", output)

    def test_one_watcher_runs_for_one_harness(self) -> None:
        watchers = subprocess.run(["pgrep", "-fc", f"{self.script}$"], capture_output=True, text=True)
        self.assertEqual(watchers.stdout.strip(), "1")


if __name__ == "__main__":
    unittest.main()
