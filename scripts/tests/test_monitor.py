import json
import subprocess
import tempfile
import unittest
from datetime import UTC, datetime, timedelta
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


def lane(run, state, updated="2026-12-01T00:00:00+00:00", unit="specs/010-a:T001", **fields):
    return {"run_id": run, "state": state, "updated": updated, "work_unit": unit,
            "workflow": "research-task", "step": "execute-task", **fields}


def fleet(*lanes, project="dzackgarza/one"):
    return {project: {"lanes": {".": list(lanes)}}}


def monitored(current, *earlier, account=None):
    with tempfile.TemporaryDirectory() as scratch:
        runs = Path(scratch)
        start = datetime(2026, 12, 20, tzinfo=UTC)
        for index, record in enumerate([*reversed(earlier), current]):
            run = runs / f"{index:08x}"
            run.mkdir()
            (run / "openmath-lanes.json").write_text(json.dumps(record))
            (run / "state.json").write_text(json.dumps({
                "run_id": run.name, "workflow_id": "openmath-orchestrator",
                "status": "completed" if index < len(earlier) else "running",
                "created_at": (start + timedelta(minutes=30 * index)).isoformat(),
                "updated_at": (start + timedelta(minutes=30 * index)).isoformat(),
            }))
            if account is not None and index == len(earlier) - 1:
                (run / "continuations.json").write_text(json.dumps(account))
        done = subprocess.run([str(FLOW), "orchestrator", "monitor", str(run)],
                              capture_output=True, text=True, timeout=60)
        if done.returncode:
            raise AssertionError(done.stderr)
        return {(found["property"], found["run"]) for found in json.loads(done.stdout)}


def fresh(minutes=5):
    return (datetime.now(UTC) - timedelta(minutes=minutes)).isoformat(timespec="seconds")


class MonitorTest(unittest.TestCase):
    def test_every_stopped_state_is_a_hold(self):
        for state in ("blocked", "stalled", "failed", "exhausted", "refused", "retired_workflow", "stuck", "unsettled",
                      "review_failed"):
            with self.subTest(state=state):
                self.assertEqual(monitored(fleet(lane("aaaa1111", state))), {("dead_hold", "aaaa1111")})

    def test_only_a_remedy_that_moved_within_the_bound_answers_a_hold(self):
        hold = lane("aaaa1111", "blocked")
        for unit in ("design:specs/001-b:aaaa1111", "prerequisite:planning:specs/010-a:T001"):
            with self.subTest(unit=unit):
                moving = lane("bbbb2222", "running", fresh(), unit)
                idle = lane("bbbb2222", "running", "2026-12-02T00:00:00+00:00", unit)
                self.assertEqual(monitored(fleet(hold, moving)), set())
                self.assertEqual(monitored(fleet(hold, idle)), {("dead_hold", "aaaa1111")})
        other = lane("bbbb2222", "running", fresh(), "prerequisite:planning:specs/010-a:T002")
        self.assertEqual(monitored(fleet(hold, other)), {("dead_hold", "aaaa1111")})

    def test_a_hold_unchanged_for_twelve_cycles_is_reported_before_the_bound(self):
        record = fleet(lane("aaaa1111", "blocked", fresh()))
        self.assertEqual(monitored(record, *[record] * 11), set())
        self.assertEqual(monitored(record, *[record] * 12), {("unchanged_hold", "aaaa1111")})

    def test_a_cycle_without_progress_is_reported_by_the_next_cycle(self):
        record = fleet(lane("aaaa1111", "blocked", fresh()))
        waits = {"aaaa1111": {"outcome": "paused", "evidence": {"kind": "prerequisite"}}}
        busy = {"aaaa1111": {"outcome": "paused", "evidence": {"kind": "active_writer"}}}
        owner = {"aaaa1111": {"outcome": "paused", "evidence": {"kind": "owner_pause"}}}
        sent = {"aaaa1111": {"outcome": "delivered", "evidence": {}}}
        moved = fleet(lane("aaaa1111", "blocked", fresh(9)))
        self.assertEqual(monitored(record, record, record, account=waits), {("stalled_cycle", "00000001")})
        self.assertEqual(monitored(record, record, record, account=busy), {("stalled_cycle", "00000001")})
        self.assertEqual(monitored(record, record, record, account=owner), set())
        self.assertEqual(monitored(record, record, record, account=sent), set())
        self.assertEqual(monitored(record, record, moved, account=waits), set())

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
