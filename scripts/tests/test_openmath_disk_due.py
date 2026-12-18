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
    return {"run_id": run_id, "workflow": "disk-repair", "work_unit": f"vm-disk:{run_id}", "tasks": "", "status": "paused", "step": "measure", "state": state, "updated": updated}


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
                    "roots": ["/workspace/nucleus/work/projects", "/workspace/nucleus/work/home"],
                    "used_percent": 67.7,
                },
            }
            for uid, name in enumerate(("research", "sage"), start=1000)
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            result = subprocess.run(
                [str(SCRIPT), handle.name], capture_output=True, text=True, timeout=60, check=True
            )
        commands = result.stdout.splitlines()
        self.assertEqual(len(commands), 1, commands)
        self.assertIn("speckit-flow start --workflow disk-repair", commands[0])

    def test_only_projects_with_an_idle_chat_an_index_no_pass_in_progress_and_an_old_measurement_are_due(self):
        now = datetime.now(UTC)
        fresh = {"time": (now - timedelta(hours=2)).isoformat()}
        old = {"time": (now - timedelta(hours=30)).isoformat()}
        snapshot = {
            "o/fresh": {"chats": [chat("c-fresh", "idle")], "lanes": {".": []}, "disk": fresh},
            "o/busy": {"chats": [chat("c-busy", "busy")], "lanes": {".": []}, "disk": None},
            "o/noindex": {"chats": [chat("c-noindex", "idle")], "lanes": None, "disk": None},
            "o/running": {"chats": [chat("c-running", "idle")], "lanes": {".": [repair("r1", "paused", old["time"])]}, "disk": old},
            "o/never": {"chats": [chat("c-busy2", "busy"), chat("c-never", "idle")], "lanes": {"wt": [], ".": []}, "disk": None},
            "o/stopped": {"chats": [chat("c-stopped", "idle")], "lanes": {
                ".": [repair("r2", "exhausted", "2026-12-09T08:00:00+00:00")],
                "wt2": [repair("r3", "blocked", "2026-12-10T08:00:00+00:00")],
            }, "disk": old},
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            printed = subprocess.run([str(SCRIPT), handle.name], capture_output=True, text=True, timeout=60, check=True).stdout.splitlines()
        self.assertEqual(printed, [], printed)


    def selection(self, snapshot):
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(snapshot, handle)
            handle.flush()
            return subprocess.run([str(SCRIPT), handle.name], capture_output=True, text=True, timeout=60, check=True).stdout.splitlines()

    def test_daily_selection_excludes_all_held_queued_and_busy_chats(self):
        held = dict(repair("research-run", "paused", datetime.now(UTC).isoformat()), workflow="research-task", holder="c-held")
        queued = dict(chat("c-queued", "idle"), queued=["message"])
        snapshot = {"o/first": {"chats": [chat("c-held", "idle"), queued, chat("c-busy", "busy")], "lanes": {".": [held]}, "disk": None},
                    "o/second": {"chats": [chat("c-free", "idle")], "lanes": {"worktree": []}, "disk": None}}
        selected = self.selection(snapshot)
        self.assertEqual(len(selected), 1, selected)
        self.assertIn("second/c-free", selected[0])
        self.assertIn("cd ~/repo/worktree", selected[0])

    def test_fresh_shared_measurement_with_no_remaining_work_suppresses_daily_start(self):
        now = datetime.now(UTC).isoformat()
        snapshot = {"o/first": {"chats": [chat("c-first", "idle")], "lanes": {".": []}, "disk": {"time": now, "due": "no", "uid": 1000}},
                    "o/second": {"chats": [chat("c-second", "idle")], "lanes": {".": []}, "disk": None}}
        self.assertEqual(self.selection(snapshot), [])

    def test_blocked_original_is_never_superseded_and_second_owner_inspects_same_epoch(self):
        now = datetime.now(UTC).isoformat()
        work = "vm-disk:20261212T1218"
        original = dict(repair("899be072", "blocked", now), work_unit=work, holder="c-owner", step="correct", block="missing trash")
        snapshot = {
            "o/original": {"chats": [chat("c-owner", "idle")], "lanes": {"assigned": [original]}, "disk": {"time": now, "sample_id": work, "uid": 1001, "due": "yes", "used_percent": 91.1, "unreadable": 1, "copies": [{"path": "/projects/other/.cache/sage-image", "uid": 1002, "bytes": 100000}]}},
            "o/other": {"chats": [chat("c-other", "idle")], "lanes": {".": []}, "disk": {"time": (datetime.now(UTC)-timedelta(days=2)).isoformat(), "uid": 1002, "due": "no"}},
        }
        selected = self.selection(snapshot)
        self.assertEqual(len(selected), 1, selected)
        self.assertIn("other/c-other", selected[0])
        self.assertIn(work + ":inspect:899be072:", selected[0])
        self.assertNotIn("--supersede", selected[0])
        snapshot["o/other"]["disk"].update(time=now, sample_id=work, kind="inventory", due="yes", inspected_at=now)
        self.assertEqual(self.selection(snapshot), [])
        original.update(state="paused")
        del original["block"]
        selected = self.selection(snapshot)
        self.assertEqual(len(selected), 1, selected)
        self.assertIn("original/c-owner", selected[0])
        self.assertIn("cd ~/repo/assigned && speckit-flow next 899be072 --holder c-owner", selected[0])

    def test_newer_owner_inventory_resolves_stale_copy_and_visibility_without_a_third_pass(self):
        now = datetime.now(UTC)
        measured = (now - timedelta(minutes=10)).isoformat()
        epoch = "vm-disk:20261212T1218"
        roots = ["/workspace/nucleus/work/projects", "/workspace/nucleus/work/home"]
        path = roots[0] + "/p-other/.cache/sage-image"
        original = dict(repair("899be072", "blocked", measured), work_unit=epoch, holder="c-owner", step="correct", block="missing trash")
        snapshot = {
            "o/original": {"chats": [chat("c-owner", "idle")], "lanes": {"assigned": [original]}, "disk": {
                "kind": "capacity", "sample_id": epoch, "incident_id": "899be072", "time": measured, "inspected_at": measured,
                "uid": 1001, "roots": roots, "due": "yes", "used_percent": 91.1,
                "unreadable": 1, "unreadable_paths": [{"path": path, "uid": 1002}],
                "copies": [{"path": path, "uid": 1002, "device": 1, "inode": 12, "bytes": 100000}]}},
            "o/other": {"chats": [chat("c-other", "idle")], "lanes": {".": []}, "disk": {
                "kind": "inventory", "sample_id": epoch, "incident_id": "899be072", "time": measured, "inspected_at": now.isoformat(),
                "uid": 1002, "roots": roots, "unreadable": 0, "unreadable_paths": [], "copies": [],
                "floor": {"time": now.isoformat(), "target_percent": 70, "met": "yes"}}},
            "o/third": {"chats": [chat("c-third", "idle")], "lanes": {".": []}, "disk": {"uid": 1003, "time": (now - timedelta(days=2)).isoformat()}},
        }
        self.assertEqual(self.selection(snapshot), [])
        # A new inaccessible root owned by an uninspected UID remains open.
        snapshot["o/other"]["disk"].update(unreadable=1, unreadable_paths=[{"path": roots[0] + "/p-third/.cache/sage-image", "uid": 1003}])
        selected = self.selection(snapshot)
        self.assertEqual(len(selected), 1, selected)
        self.assertIn("third/c-third", selected[0])



if __name__ == "__main__":
    unittest.main()
