"""Exercise the launcher installer with private binaries and service checks."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path


INSTALLER = Path(__file__).resolve().parents[2] / "opencode/scripts/maintenance/install-openmath-launcher"


def executable(path: Path, script: str) -> None:
    path.write_text("#!/bin/sh\nset -eu\n" + script + "\n")
    path.chmod(0o755)


class OpenMathInstallerTest(unittest.TestCase):
    def setUp(self) -> None:
        home = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.target = home / ".opencode/bin/opencode"
        self.target.parent.mkdir(parents=True)
        self.candidate = home / "candidate"
        self.scratch = home / "build"
        self.scratch.mkdir()
        self.checks = home / "checks"
        tools = home / "tools"
        tools.mkdir()
        self.env = {
            "HOME": str(home),
            "TMPDIR": str(self.scratch),
            "PATH": f"{tools}{os.pathsep}{os.environ['PATH']}",
        }
        version = 'echo "opencode v2.5.1"'
        executable(self.target, version)
        executable(self.candidate, 'test "$1" = --version\n' + version)
        executable(tools / "git", 'test "$1" = clone\nexit 37')
        check = """
test -x "$OPENCODE_V2_BIN"
test "$OPENCODE_V2_BIN" != "$HOME/.opencode/bin/opencode"
cmp "$OPENCODE_V2_BIN" "$HOME/candidate"
printf '%s\\n' "$1" >> "$HOME/checks"
"""
        executable(tools / "just", check)
        executable(tools / "python3", check + 'exit "${CHECK_RESULT:-0}"')

    def install(self, *args: Path, expected: int = 0) -> None:
        old = self.target.stat().st_ino
        candidate = self.candidate.read_bytes()
        result = subprocess.run(
            [INSTALLER, *args], env=self.env, capture_output=True, text=True, timeout=15
        )
        self.assertEqual(result.returncode, expected, result.stderr)
        self.assertEqual(self.candidate.read_bytes(), candidate)
        if expected:
            self.assertEqual(self.target.stat().st_ino, old)
        else:
            self.assertEqual(self.target.read_bytes(), candidate)
        self.assertEqual(list(self.target.parent.iterdir()), [self.target])
        self.assertEqual(list(self.scratch.iterdir()), [])

    def test_repeated_install_keeps_only_the_validated_launcher(self) -> None:
        for _ in range(2):
            self.install(self.candidate)
        self.assertEqual(
            self.checks.read_text().splitlines(),
            ["test-opencode-service-credentials", "opencode/scripts/tests/test_service_environment.py"] * 2,
        )

    def test_rejected_version(self) -> None:
        executable(self.candidate, 'echo "wrong version"')
        self.install(self.candidate, expected=1)
        self.assertFalse(self.checks.exists())

    def test_failed_service_check(self) -> None:
        self.env["CHECK_RESULT"] = "23"
        self.install(self.candidate, expected=23)

    def test_failed_build(self) -> None:
        self.install(expected=37)
