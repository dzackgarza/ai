from __future__ import annotations

import json
import subprocess
import sys
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HOOK = REPOSITORY / "hooks" / "agy-command-timeout.py"


class AgyCommandTimeoutTest(unittest.TestCase):
    def invoke(self, payload: dict) -> dict:
        proc = subprocess.run(
            [sys.executable, str(HOOK)],
            input=json.dumps(payload),
            text=True,
            capture_output=True,
            check=True,
        )
        return json.loads(proc.stdout)

    def test_injects_default_timeout_when_omitted_on_non_daemon(self) -> None:
        result = self.invoke(
            {
                "toolCall": {
                    "id": "call_1",
                    "name": "run_command",
                    "args": {
                        "CommandLine": "just render-tab foo.gp",
                        "WaitMsBeforeAsync": 10000,
                    },
                }
            }
        )
        self.assertEqual(
            result,
            {
                "decision": "allow",
                "overwrite": {"NotificationTimeoutSeconds": 120},
            },
        )

    def test_preserves_explicit_positive_timeout(self) -> None:
        result = self.invoke(
            {
                "toolCall": {
                    "id": "call_2",
                    "name": "run_command",
                    "args": {
                        "CommandLine": "just build",
                        "WaitMsBeforeAsync": 10000,
                        "NotificationTimeoutSeconds": 60,
                    },
                }
            }
        )
        self.assertEqual(result, {})

    def test_skips_daemon_commands(self) -> None:
        result = self.invoke(
            {
                "toolCall": {
                    "id": "call_3",
                    "name": "run_command",
                    "args": {
                        "CommandLine": "vite dev",
                        "WaitMsBeforeAsync": 500,
                        "IsDaemon": True,
                    },
                }
            }
        )
        self.assertEqual(result, {})

    def test_ignores_other_tools(self) -> None:
        result = self.invoke(
            {
                "toolCall": {
                    "id": "call_4",
                    "name": "read_file",
                    "args": {"Path": "/tmp/a"},
                }
            }
        )
        self.assertEqual(result, {})

    def test_replaces_non_positive_timeout(self) -> None:
        result = self.invoke(
            {
                "toolCall": {
                    "id": "call_5",
                    "name": "run_command",
                    "args": {
                        "CommandLine": "sleep 10",
                        "WaitMsBeforeAsync": 500,
                        "NotificationTimeoutSeconds": 0,
                    },
                }
            }
        )
        self.assertEqual(
            result,
            {
                "decision": "allow",
                "overwrite": {"NotificationTimeoutSeconds": 120},
            },
        )


if __name__ == "__main__":
    unittest.main()
