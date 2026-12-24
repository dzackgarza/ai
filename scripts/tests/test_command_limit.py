from __future__ import annotations

import json
import os
import re
import signal
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HOOKS = REPOSITORY / "hooks"
POLICY = "spec-kit/workflows/README.md"
RULES = (
    "One focused case",
    "Smallest specimen first",
    "Full suites last",
    "No larger limit",
    "No division of one run",
    "No polling",
    "Unavoidable builds",
)
SHORT = {"command_limit_seconds": 2, "command_limit_build_seconds": 6}


class CommandLimitTest(unittest.TestCase):
    def setUp(self) -> None:
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.root = Path(directory.name)
        text = (HOOKS / "command-limit.sh").read_text()
        for name, seconds in SHORT.items():
            text, count = re.subn(rf"^{name}=\d+$", f"{name}={seconds}", text, flags=re.MULTILINE)
            self.assertEqual(count, 1)
        (self.root / "command-limit.sh").write_text(text)
        (self.root / "lake").write_text('#!/bin/sh\nsleep 3\nexit 3\n')
        (self.root / "lake").chmod(0o755)
        self.environment = os.environ | {
            "CLAUDE_PLUGIN_ROOT": str(self.root),
            "CLAUDE_ENV_FILE": str(self.root / "session.sh"),
            "CLAUDE_CODE_REMOTE": "true",
            "PATH": f"{self.root}:{os.environ['PATH']}",
        }
        plugin = json.loads((HOOKS / ".claude-plugin/plugin.json").read_text())
        start = plugin["hooks"]["SessionStart"][0]["hooks"][0]["command"]
        subprocess.run(["bash", "-c", start], env=self.environment, check=True)

    def run_command(self, command: str) -> tuple[int, str, float]:
        started = time.monotonic()
        with (self.root / "output").open("w+") as output:
            shell = subprocess.run(
                ["bash", "-c", f"{(self.root / 'session.sh').read_text()}\n{command}"],
                stdout=output,
                stderr=output,
                env=self.environment,
                cwd=self.root,
                start_new_session=True,
                timeout=20,
            )
            output.seek(0)
            return shell.returncode, output.read(), time.monotonic() - started

    def alive(self, seconds: str) -> bool:
        return subprocess.run(["pgrep", "-f", f"^sleep {seconds}$"], capture_output=True).returncode == 0

    def assert_explains_and_names_the_policy(self, output: str) -> None:
        self.assertRegex(output, r"(?s)\nWhy: \S.*\nNext: \S.*\nPolicy, with the reason for each rule: ")
        address = re.search(rf"https://github\.com/dzackgarza/ai/blob/main/{re.escape(POLICY)}#(\S+)", output)
        self.assertIsNotNone(address, output)
        self.assertIn("specs/000-feedback-loop/spec.md", output)
        read = re.search(r"curl -fsSL https://raw\.githubusercontent\.com/dzackgarza/ai/main/(\S+) \| (sed .+)", output)
        self.assertIsNotNone(read, output)
        with (REPOSITORY / read[1]).open() as policy:
            section = subprocess.run(["bash", "-c", read[2]], stdin=policy, capture_output=True, text=True, check=True)
        heading, _, rules = section.stdout.partition("\n")
        self.assertEqual(heading.removeprefix("### ").lower().replace(" ", "-"), address[1])
        explained = {}
        for paragraph in rules.strip().split("\n\n"):
            if name := re.match(r"\*\*(.+?)\.\*\*", paragraph):
                explained[name[1]] = "\nWhy: " in paragraph
        self.assertEqual(explained, dict.fromkeys(RULES, True))

    def test_a_long_command_and_its_children_are_ended_and_the_agent_is_told(self) -> None:
        code, output, seconds = self.run_command("echo started; (sleep 31.1; echo survived) & sleep 31.2; echo survived")
        self.assertEqual(code, -signal.SIGTERM)
        self.assertIn("started\n\nThis command reached the 2-second limit", output)
        self.assertNotIn("survived", output)
        self.assert_explains_and_names_the_policy(output)
        self.assertLess(seconds, 4)
        self.assertFalse(self.alive("31.1") or self.alive("31.2"))

    def test_a_command_that_ignores_the_first_signal_is_ended(self) -> None:
        code, _, seconds = self.run_command("trap '' TERM; while :; do sleep 0.2; done")
        self.assertEqual(code, -signal.SIGKILL)
        self.assertLess(seconds, 9)

    def test_processes_that_a_finished_command_left_are_ended(self) -> None:
        code, output, seconds = self.run_command(
            "nohup sleep 32.1 >/dev/null 2>&1 & setsid sleep 32.2 >/dev/null 2>&1 & sleep 0.5; echo done"
        )
        self.assertEqual((code, output), (0, "done\n"))
        self.assertLess(seconds, 2)
        self.assertTrue(self.alive("32.1") and self.alive("32.2"))
        time.sleep(8)
        self.assertFalse(self.alive("32.1") or self.alive("32.2"))
        self.assertEqual((self.root / "output").read_text(), "done\n")

    def test_a_short_command_is_unchanged(self) -> None:
        code, output, seconds = self.run_command("cd /; sleep 0.1 & wait; echo \"it's $PWD\" >&2; exit 7")
        self.assertEqual((code, output), (7, "it's /\n"))
        self.assertLess(seconds, 1)

    def test_a_listed_build_has_the_longer_limit(self) -> None:
        code, output, _ = self.run_command("long_build lake update; echo built $?; sleep 33.2; echo survived")
        self.assertEqual(code, -signal.SIGTERM)
        self.assertIn("built 3\n\nThis command reached the 2-second limit", output)
        self.assertNotIn("survived", output)

    def test_other_commands_are_refused_the_longer_limit(self) -> None:
        code, output, _ = self.run_command("long_build sleep 33.1")
        self.assertEqual(code, 2)
        self.assertIn("\nlake update\n", output)
        self.assert_explains_and_names_the_policy(output)


if __name__ == "__main__":
    unittest.main()
