import json
import subprocess
import tempfile
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
HOLDER = "ses_holder000000001"
PARENT = "ses_parent000000001"
ROOTS = ["ses_d87057280ffeX3NysMA50wKsMM", "ses_d86ada621ffeaIEjkiTTj5JilP"]
UNKNOWN = {
    "kind": "preserve-unknown-owner",
    "ownership_gap": "parent, holder, native occurrence or operation contract is unknown",
}
IN_BOUND = {"kind": "preserve-in-bound"}
DECLARED = {"kind": "preserve-declared-result"}


def occurrence(*arguments, record=None):
    return subprocess.run(
        [str(FLOW), "occurrence", *map(str, arguments)],
        input=json.dumps(record) + "\n",
        capture_output=True,
        text=True,
        timeout=20,
    )


def accepted(*arguments, record=None):
    done = occurrence(*arguments, record=record)
    if done.returncode:
        raise AssertionError(done.stderr)
    return json.loads(done.stdout)


def reclaim(run, interrupt):
    return {
        "kind": "reclaim-exhausted",
        "recovery": {"kind": "next", "run": run},
        "interrupt_live_turn": interrupt,
        "preserve_source_and_native_evidence": True,
    }


def command(argv=("speckit-flow", "advance"), seconds=60, **changes):
    return {
        "argv": list(argv),
        "expected_result": "expected stage result",
        "result_log": "advance result log",
        "bound": {"seconds": seconds, "source": "focused-default"},
        **changes,
    }


def orientation(receipt="orientation receipt"):
    return {
        "receipt": receipt,
        "layout_inspected": True,
        "governing_documents_read": True,
        "markdown_paths_scanned": True,
        "unfamiliar_files_opened": True,
        "relevant_documents_read": True,
    }


def contract(**changes):
    record = {
        "work_type": "owner-sdd",
        "run": "abc123",
        "occurrence": "delivery-loop/0/task-loop/0/execute",
        "holder": HOLDER,
        "checkout": "/tmp/systemic-fixture",
        "orientation": orientation(),
        "owner_surface": "scripts",
        "assigned_paths": ["scripts/speckit-flow"],
        "advance": command(),
        "commission_sha256": "a" * 64,
        "recovery": {"kind": "next", "run": "abc123"},
        **changes,
    }
    return {key: value for key, value in record.items() if value is not None}


def place():
    return {
        "run": "abc123",
        "occurrence": "execute",
        "holder": HOLDER,
        "parent": PARENT,
        "checkout": "/tmp/systemic-fixture",
        "operation": {
            "kind": "initial-implementation",
            "orientation": orientation(),
            "owner_surface": "scripts",
            "assigned_paths": ["scripts/speckit-flow"],
            "advance": command(),
        },
        "recovery": {"kind": "next", "run": "abc123"},
    }


def turn(state="running", writes=1, repeated=False, attempted=False, result=None):
    return {
        "state": state,
        "orientation_complete": True,
        "owner_surface_inspected": True,
        "scoped_writes_used": writes,
        "advance_attempted": attempted,
        "repeated_or_unrelated_activity": repeated,
        "result": result,
    }


def job(elapsed, **changes):
    return {
        "session_id": HOLDER,
        "run": "abc123",
        "occurrence": "execute",
        "kind": "native",
        "status": "running",
        "operation": command(),
        "elapsed_seconds": elapsed,
        **changes,
    }


def inventory(roots=ROOTS):
    return {
        "roots": roots,
        "old_roots_inactive_and_archived": True,
        "returns_consumed_or_replacements_live": True,
        "unfinished_owned_automations": 0,
        "attended_unrelated_active_work_preserved": True,
        "source_preserved": True,
    }


class OperationContractTest(unittest.TestCase):
    def initial(self, progress, actual=None, found=True):
        return accepted(
            "initial",
            record={"occurrence": place() if found else None, "turn": progress, "actual_job": actual},
        )

    def test_strict_records_refuse_illegal_states(self):
        self.assertNotEqual(occurrence("contract", record=contract(advance=command(seconds=0))).returncode, 0)
        self.assertNotEqual(occurrence("migration", record=inventory(ROOTS[:1])).returncode, 0)
        late = {"occurrence": place(), "turn": turn(), "actual_job": job(-1)}
        self.assertNotEqual(occurrence("initial", record=late).returncode, 0)
        unnamed = {"occurrence": {**place(), "operation": "initial-implementation"}, "turn": turn()}
        self.assertNotEqual(occurrence("initial", record=unnamed).returncode, 0)

        self.assertEqual(self.initial(turn(), found=False), UNKNOWN)
        self.assertEqual(self.initial(turn(repeated=True)), reclaim("abc123", True))
        self.assertEqual(self.initial(turn(state="ended")), reclaim("abc123", False))
        self.assertEqual(self.initial(turn(), job(10)), IN_BOUND)
        self.assertEqual(self.initial(turn(result="advance result log")), DECLARED)
        self.assertEqual(accepted("migration", record=inventory()), {"kind": "enable-general-timer"})

    def test_initial_contract_is_required_and_reaches_worker(self):
        for changes in (
            {"owner_surface": None},
            {"owner_surface": ""},
            {"assigned_paths": []},
            {"assigned_paths": None},
            {"holder": ""},
            {"occurrence": ""},
            {"checkout": "relative-checkout"},
            {"owner_surface": "elsewhere"},
        ):
            self.assertNotEqual(occurrence("contract", record=contract(**changes)).returncode, 0, changes)
        order = accepted("contract", record=contract())
        self.assertEqual(order["kind"], "initial-implementation")
        self.assertEqual(order["orientation"]["layout_inspected"], True)
        self.assertEqual(order["advance"]["argv"], ["speckit-flow", "advance"])
        digest = accepted("digest", record=contract())
        self.assertEqual(len(digest), 64)
        with tempfile.TemporaryDirectory() as directory:
            locator = Path(directory) / "operation-contract.json"
            saved = accepted("persist", locator, record=contract())
            self.assertEqual(saved, {"contract": order, "sha256": digest})
            self.assertEqual(accepted("load", locator), saved)
            locator.write_text(locator.read_text().replace(digest, "b" * 64))
            self.assertNotEqual(occurrence("load", locator).returncode, 0)
        corrective = accepted(
            "contract",
            record=contract(
                kind="corrective-implementation",
                orientation=orientation("retained hook failure log"),
                recovery={"kind": "resume", "run": "abc123"},
                prior_failure="retained hook failure log",
            ),
        )
        self.assertEqual(corrective["kind"], "corrective-implementation")
        self.assertEqual(corrective["prior_failure"], "retained hook failure log")

    def decide(self, progress, attempted=None, elapsed=None):
        order = contract(occurrence="execute")
        return accepted(
            "decide",
            record={
                "persisted": {"contract": order, "sha256": accepted("digest", record=order)},
                "holder": HOLDER,
                "parent": PARENT,
                "turn": progress,
                "attempted": attempted,
                "job": None
                if elapsed is None
                else {
                    "id": "job_advance1",
                    "sessionID": HOLDER,
                    "kind": "shell",
                    "status": "running",
                    "time": {"started": 1000},
                },
                "elapsed_seconds": elapsed,
            },
        )

    def attempt(self, **changes):
        return {
            "session_id": HOLDER,
            "run": "abc123",
            "occurrence": "execute",
            "operation": command(),
            **changes,
        }

    def test_finished_idle_and_inbound_are_distinct_outcomes(self):
        finished = self.decide(turn(state="ended", result="advance result log"))
        idle = self.decide(turn(state="idle"))
        inbound = self.decide(turn(), self.attempt(), 10)
        expired = self.decide(turn(), self.attempt(), 60)
        self.assertEqual(finished, DECLARED)
        self.assertEqual(idle, reclaim("abc123", False))
        self.assertEqual(inbound, IN_BOUND)
        self.assertEqual(expired, reclaim("abc123", True))

    def test_same_bound_wrong_operation_is_not_preserved(self):
        progress = turn(attempted=True)
        for changes in (
            {"operation": command(argv=("speckit-flow", "advance", "wrong-option"))},
            {"operation": command(expected_result="different expected result")},
            {"operation": command(result_log="different result log")},
            {"run": "def456"},
            {"occurrence": "other-occurrence"},
        ):
            self.assertEqual(
                self.decide(progress, self.attempt(**changes), 10), reclaim("abc123", True), changes
            )
        self.assertEqual(self.decide(progress, self.attempt(), 10), IN_BOUND)


if __name__ == "__main__":
    unittest.main()
