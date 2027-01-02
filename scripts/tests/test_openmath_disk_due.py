import json
from datetime import UTC, datetime, timedelta
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "openmath-disk-due"


def chat(name, state):
    return {"chat": name, "state": state, "queued": [], "model": None}


def repair(run_id, state, updated):
    return {
        "run_id": run_id,
        "workflow": "disk-repair",
        "work_unit": f"vm-disk:{run_id}",
        "tasks": "",
        "status": "paused",
        "step": "measure",
        "state": state,
        "updated": updated,
    }


class OpenMathDiskDueTest(unittest.TestCase):
    def test_one_vm_has_one_daily_maintenance_assignment(self):
        old = (datetime.now(UTC) - timedelta(hours=30)).isoformat()
        snapshot = {
            f"o/{name}": {
                "chats": [chat(f"c-{name}", "idle")],
                "lanes": {".": []},
                "disk": {
                    "time": old,
                    "uid": uid,
                    "roots": [
                        "/workspace/nucleus/work/projects",
                        "/workspace/nucleus/work/home",
                    ],
                    "used_percent": 67.7,
                },
            }
            for uid, name in enumerate(("research", "sage"), start=1000)
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            result = subprocess.run(
                [str(SCRIPT), handle.name],
                capture_output=True,
                text=True,
                timeout=60,
                check=True,
            )
        commands = result.stdout.splitlines()
        self.assertEqual(len(commands), 1, commands)
        self.assertIn("speckit-flow start --workflow disk-repair", commands[0])

    def test_only_projects_with_an_idle_chat_an_index_no_pass_in_progress_and_an_old_measurement_are_due(
        self,
    ):
        now = datetime.now(UTC)
        fresh = {"time": (now - timedelta(hours=2)).isoformat()}
        old = {"time": (now - timedelta(hours=30)).isoformat()}
        snapshot = {
            "o/fresh": {
                "chats": [chat("c-fresh", "idle")],
                "lanes": {".": []},
                "disk": fresh,
            },
            "o/busy": {
                "chats": [chat("c-busy", "busy")],
                "lanes": {".": []},
                "disk": None,
            },
            "o/noindex": {
                "chats": [chat("c-noindex", "idle")],
                "lanes": None,
                "disk": None,
            },
            "o/running": {
                "chats": [chat("c-running", "idle")],
                "lanes": {".": [repair("r1", "paused", old["time"])]},
                "disk": old,
            },
            "o/never": {
                "chats": [chat("c-busy2", "busy"), chat("c-never", "idle")],
                "lanes": {"wt": [], ".": []},
                "disk": None,
            },
            "o/stopped": {
                "chats": [chat("c-stopped", "idle")],
                "lanes": {
                    ".": [repair("r2", "exhausted", "2026-12-09T08:00:00+00:00")],
                    "wt2": [repair("r3", "blocked", "2026-12-10T08:00:00+00:00")],
                },
                "disk": old,
            },
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            printed = subprocess.run(
                [str(SCRIPT), handle.name],
                capture_output=True,
                text=True,
                timeout=60,
                check=True,
            ).stdout.splitlines()
        stamp = printed[0].rsplit("vm-disk:", 1)[1].rstrip("'")
        self.assertEqual(
            printed,
            [
                f"uv run openmath-status say never/c-never 'git -C ~/ai pull -q --ff-only && cd ~/repo/. && speckit-flow start --workflow disk-repair --holder c-never vm-disk:{stamp}'",
                f"uv run openmath-status say stopped/c-stopped 'git -C ~/ai pull -q --ff-only && cd ~/repo/wt2 && speckit-flow start --workflow disk-repair --holder c-stopped --supersede r3 vm-disk:{stamp}'",
            ],
        )

    def test_a_malformed_record_of_one_project_leaves_the_turn_of_the_others(self):
        def project(name, time, checkout="."):
            return {
                "chats": [chat(f"c-{name}", "idle")],
                "lanes": {checkout: []},
                "disk": {"time": time, "roots": [f"/{name}"]},
            }

        old = (datetime.now(UTC) - timedelta(hours=30)).isoformat()
        snapshot = {
            "o/quote": project("quote", old, "it's"),
            "o/text": project("text", "not-a-time"),
            "o/none": project("none", None),
            "o/good": project("good", old),
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            result = subprocess.run([str(SCRIPT), handle.name], capture_output=True, text=True, timeout=60)
        self.assertEqual(result.returncode, 0, result.stderr)
        targets = {line.split()[4] for line in result.stdout.splitlines()}
        self.assertEqual(targets, {"text/c-text", "none/c-none", "good/c-good"})
        self.assertIn("o/text has no readable time", result.stderr)
        self.assertIn("o/quote is not safe to quote", result.stderr)


if __name__ == "__main__":
    unittest.main()
