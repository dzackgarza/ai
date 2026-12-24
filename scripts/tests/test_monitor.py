import json
import subprocess
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
FLOW = REPO / "spec-kit/workflows/formal/.lake/build/bin/flow"
CYCLES = REPO / "scripts/tests/fixtures/openmath-cycles"
FIRST = CYCLES / "630ee5f7/openmath-lanes.json"
SECOND = CYCLES / "b979a5ec/openmath-lanes.json"


def holds(time):
    done = subprocess.run(
        [str(FLOW), "monitor", "holds", str(FIRST), time],
        capture_output=True,
        text=True,
        timeout=60,
    )
    return done.returncode, {
        lane["run"] for lane in json.loads(done.stdout)["violations"]
    }


class MonitorTest(unittest.TestCase):
    def test_a_run_blocked_on_12_december_fails_at_the_first_cycle_after_24_hours(self):
        _, before = holds("2026-12-13T12:00:00Z")
        code, after = holds("2026-12-13T13:00:00Z")
        self.assertNotIn("899be072", before)
        self.assertIn("899be072", after)
        self.assertEqual(code, 1)

    def test_a_hold_whose_only_remedies_are_stopped_stays_a_violation(self):
        _, found = holds("2026-12-17T18:00:00Z")
        self.assertLessEqual({"05306e39", "7375f6bb", "565551e3"}, found)

    def test_a_violation_stays_until_the_record_changes(self):
        seen = set()
        for day in range(12, 17):
            for hour in (0, 12):
                _, found = holds(f"2026-12-{day}T{hour:02d}:00:00Z")
                self.assertLessEqual(seen, found)
                seen = found

    def test_two_equal_records_are_a_stall_and_a_changed_record_is_not(self):
        same = subprocess.run(
            [str(FLOW), "monitor", "stall", str(FIRST), str(FIRST)],
            capture_output=True,
            text=True,
            timeout=60,
        )
        moved = subprocess.run(
            [str(FLOW), "monitor", "stall", str(FIRST), str(SECOND)],
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual((same.returncode, moved.returncode), (1, 0))


if __name__ == "__main__":
    unittest.main()
