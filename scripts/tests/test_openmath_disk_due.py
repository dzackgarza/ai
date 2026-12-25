import json
import os
import shlex
import shutil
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
                f"uv run openmath-status say never/c-never 'git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/. && speckit-flow start --workflow disk-repair --holder c-never vm-disk:{stamp}'",
                f"uv run openmath-status say stopped/c-stopped 'git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash && cd ~/repo/wt2 && speckit-flow start --workflow disk-repair --holder c-stopped --supersede r3 vm-disk:{stamp}'",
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

    def test_dispatched_line_installs_managed_trash_in_a_home_with_uv(self):
        repo = Path(__file__).resolve().parents[2]
        uv = shutil.which("uv")
        self.assertIsNotNone(
            uv, "uv is required to run this test through just test-file"
        )
        with tempfile.TemporaryDirectory(prefix="openmath-disk-due-line-") as directory:
            home = Path(directory) / "home"
            home.mkdir()
            bindir = home / "bin"
            bindir.mkdir()
            flow = bindir / "speckit-flow"
            flow.write_text(
                '#!/usr/bin/env bash\nprintf \'%s\\n\' "$*" >> "$HOME/speckit-flow.log"\n'
            )
            flow.chmod(0o755)
            for checkout in (home / "ai", home / "repo/wt"):
                checkout.parent.mkdir(parents=True, exist_ok=True)
                subprocess.run(
                    ["git", "clone", "-q", "--no-hardlinks", str(repo), str(checkout)],
                    capture_output=True,
                    text=True,
                    timeout=60,
                    check=True,
                )
            snapshot = {
                "o/never": {
                    "chats": [chat("c-never", "idle")],
                    "lanes": {"wt": []},
                    "disk": None,
                }
            }
            with tempfile.NamedTemporaryFile(
                "w", suffix=".json", dir=directory
            ) as handle:
                json.dump(snapshot, handle)
                handle.flush()
                produced = subprocess.run(
                    [str(SCRIPT), handle.name],
                    capture_output=True,
                    text=True,
                    timeout=60,
                    check=True,
                ).stdout.splitlines()
            self.assertEqual(len(produced), 1, produced)
            line = shlex.split(produced[0])[-1]
            gitconfig = home / ".gitconfig"
            gitconfig.write_text(
                "[user]\n\tname = Disk due fixture\n\temail = fixture@example.invalid\n"
            )
            env = {
                **os.environ,
                "HOME": str(home),
                "PATH": f"{bindir}:{Path(uv).parent}:/usr/bin:/bin",
                "GIT_CONFIG_GLOBAL": str(gitconfig),
                "GIT_CONFIG_SYSTEM": "/dev/null",
            }
            for name in (
                "GIT_INDEX_FILE",
                "SPECKIT_GIT_RUN",
                "SPECKIT_GIT_STEP",
                "SPECKIT_COMMIT_MESSAGE_FILE",
            ):
                env.pop(name, None)
            result = subprocess.run(
                ["bash", "-c", line],
                env=env,
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            started = (home / "speckit-flow.log").read_text().strip()
            self.assertTrue(
                started.startswith(
                    "start --workflow disk-repair --holder c-never vm-disk:"
                ),
                started,
            )
            trash = home / ".local/bin/trash"
            self.assertTrue(
                trash.is_file(),
                f"dispatched line {line!r} left no trash at {trash} in a home with uv",
            )
            version = subprocess.run(
                [str(trash), "--version"], capture_output=True, text=True, timeout=60
            )
            self.assertEqual(version.returncode, 0, version.stderr)
            self.assertEqual(version.stdout.strip(), "0.23.11.10")
            empty = subprocess.run(
                [str(home / ".local/bin/trash-empty"), "--version"],
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(empty.returncode, 0, empty.stderr)
            disposable = home / "repo/wt/disposable.txt"
            disposable.write_text("scratch\n")
            trash_dir = home / ".local/share/disk-repair-trash/test-run"
            moved = subprocess.run(
                [str(trash), "--trash-dir", str(trash_dir), str(disposable)],
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(moved.returncode, 0, moved.stdout + moved.stderr)
            self.assertFalse(disposable.exists())
            self.assertEqual(
                (trash_dir / "files/disposable.txt").read_text(), "scratch\n"
            )


if __name__ == "__main__":
    unittest.main()
