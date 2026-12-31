"""The queue that reads each filed request on the review host without a session."""

import json
import runpy
import sys
import tempfile
import time
import unittest
from datetime import datetime, timezone
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[2] / "spec-kit/workflows/clerk/review-queue"
QUEUE = runpy.run_path(str(SCRIPT))
START = datetime(2026, 12, 31, tzinfo=timezone.utc).timestamp()

READER = """#!{python}
import json, pathlib, sys
place = pathlib.Path(__file__).parent
with open(place / "started", "a") as log:
    log.write(sys.argv[1] + "\\n")
if (place / "quota").exists():
    answers = [{{"unfinished": "No quota."}}]
else:
    answers = [{{"reviewer": {{"model": name}}}} for name in ("one", "two")]
for answer in answers:
    number = len(list((place / "entries").iterdir())) + 1
    entry = {{"form": "review", "request": int(sys.argv[1]), "number": number, "filed": "2026-12-31T00:00:00Z", **answer}}
    (place / f"entries/{{number:06}}.json").write_text(json.dumps(entry))
"""


class ReviewQueueTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.place = Path(directory.name)
        (self.place / "entries").mkdir()
        (self.place / "reader").write_text(READER.format(python=sys.executable))
        (self.place / "reader").chmod(0o755)
        self.queue = self.restarted()

    def restarted(self, after=0):
        return QUEUE["Queue"](self.place / "entries", after, str(self.place / "reader"))

    def ask(self, unit, policies=()):
        number = len(list((self.place / "entries").iterdir())) + 1
        subject = {"repository": "o/r", "phase": "contribution", "runs": ["run"], "unit": unit, "policies": list(policies)}
        (self.place / f"entries/{number:06}.json").write_text(json.dumps(
            {"form": "request", "number": number, "subject": subject, "filed": "2026-12-31T00:00:00Z"}))
        return number

    def turn(self, queue, now=START):
        """One look at the register, and the end of the readings that it started, one after the other."""
        queue.turn(now)
        for child in queue.running.values():
            child.wait(timeout=10)

    def started(self):
        log = self.place / "started"
        return [int(line) for line in log.read_text().split()] if log.exists() else []

    def test_each_request_is_read_once_also_after_a_restart(self):
        first = self.ask("T001")
        self.turn(self.queue)
        self.turn(self.queue)
        self.assertEqual(self.started(), [first])
        second = self.ask("T002")
        self.turn(self.restarted())
        self.assertEqual(self.started(), [first, second])
        self.turn(self.restarted())
        self.turn(self.queue)
        self.assertEqual(self.started(), [first, second])

    def test_a_reading_without_an_answer_is_repeated_after_a_pause(self):
        (self.place / "quota").touch()
        self.ask("T001")
        for now, count in ((START, 1), (START + 59, 1), (START + 60, 2), (START + 179, 2), (START + 180, 3)):
            self.turn(self.queue, now)
            self.assertEqual(len(self.started()), count, now)
        self.turn(self.restarted(), START + 180)
        self.assertEqual(len(self.started()), 3)
        (self.place / "quota").unlink()
        self.turn(self.restarted(), START + 86400)
        self.turn(self.restarted(), START + 2 * 86400)
        self.assertEqual(len(self.started()), 4)

    def test_a_later_request_for_the_same_work_replaces_an_unread_one(self):
        self.ask("T001")
        later = self.ask("T001")
        self.turn(self.queue)
        self.assertEqual(self.started(), [later])
        for _ in range(2):
            self.ask("T002", ["fidelity"])
        self.queue.turn(START)
        self.assertEqual(sorted(self.queue.running), [5, 6])
        for child in self.queue.running.values():
            child.wait(timeout=10)

    def test_requests_from_before_the_queue_stay_unread(self):
        old = self.ask("T001")
        new = self.ask("T002")
        self.turn(self.restarted(after=old))
        self.assertEqual(self.started(), [new])

    def test_at_most_two_readings_run_at_the_same_time(self):
        for unit in ("T001", "T002", "T003"):
            self.ask(unit)
        (self.place / "reader").write_text("#!/bin/sh\nexec sleep 60\n")
        self.queue.turn(time.time())
        self.assertEqual(len(self.queue.running), 2)
        for child in self.queue.running.values():
            child.kill()
            child.wait()


if __name__ == "__main__":
    unittest.main()
