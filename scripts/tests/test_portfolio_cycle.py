import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml


class PortfolioCycle(unittest.TestCase):
    def test_recovery(self):
        definition = Path(__file__).resolve().parents[2] / "spec-kit/workflows/coordinate-workstream.yml"
        steps = yaml.safe_load(definition.read_text())["steps"]
        cycle = next(step for step in steps if step["id"] == "coordination")
        decision = next(step for step in cycle["steps"] if step["id"] == "portfolio-cycle")
        due = "2026-12-18T13:02:00Z"
        report = (
            f"Open commitments:\n  portfolio-antidrop due {due}\nRecorded drops:\n"
            f"  portfolio-antidrop {due}\nDriverless commissions now:\n"
            f"  ff55b5af of portfolio-antidrop idle since {due}\n  579016fa of other idle since {due}\n\n"
        )
        with tempfile.TemporaryDirectory() as directory:
            ssh = Path(directory) / "ssh"
            ssh.write_text('#!/bin/sh\nprintf "%s\\n" "$WATCH"\n')
            ssh.chmod(0o755)
            env = dict(os.environ, PATH=directory + ":" + os.environ["PATH"], WATCH=json.dumps(dict(report=report)),
                       RUN="3920f0dd", UNIT="portfolio-antidrop")
            result = json.loads(subprocess.check_output(["sh", "-c", decision["run"]], env=env))
        self.assertEqual(result.get("recovery"), {
            "coordinator": "3920f0dd", "workstream": "portfolio-antidrop", "drops": [due], "driverless": ["ff55b5af"]
        })
        self.assertIn(report, result["report"])


if __name__ == "__main__":
    unittest.main()
