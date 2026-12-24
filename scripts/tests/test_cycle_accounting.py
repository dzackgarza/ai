"""Offline checks on emitted data predicates. No workflow, shell, agent or provider."""
import itertools
import json
import subprocess
import sys
import tempfile
import unittest
from datetime import UTC, datetime, timedelta
from pathlib import Path
from unittest.mock import patch


WORKFLOWS = Path(__file__).resolve().parents[2] / "spec-kit/workflows"
sys.path.insert(0, str(WORKFLOWS))
from test_openmath_ordered_actions import PROJECT, fleet, lane, only_decisions, operations, decide, FLOW, recorded, authorized, can_resume


def account_cycle(plan, facts, checked, work, returns):
    return decide("account-cycle", {
        "plan": plan, "facts": facts, "checked": checked, "work": work, "returns": returns,
    })


class SyntaxTest(unittest.TestCase):
    def test_compiler_rejects_nested_program_syntax_before_publication(self):
        bad = {"id": "program", "type": "shell", "run": "if true; then"}
        checked = subprocess.run(
            [str(WORKFLOWS / "formal/.lake/build/bin/flow"), "workflows", "syntax"],
            input=json.dumps([{"id": "outer", "type": "if", "then": [bad]}]),
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(checked.returncode, 1, checked.stderr)
        self.assertIn("Shell syntax in input/program", checked.stderr)


class AccountingTest(unittest.TestCase):
    def setUp(self):
        self.enterContext(patch("subprocess.Popen", side_effect=only_decisions))
        self.account = account_cycle
        self.facts = fleet(PROJECT, "fixture/two")
        self.decisions = operations(self.facts)
        self.results = {
            row["run_id"]: dict(row, delivery="id/" + row["run_id"])
            for row in self.facts["lanes"] if self.decisions[row["key"]]["kind"] == "recover"
        }
        self.assertEqual(set(self.results), {"one", "two"})

    def evaluate(self):
        return self.account({"decisions": self.decisions}, self.facts, {}, {}, self.results)

    def test_each_assignment_has_a_separate_result(self):
        account = self.evaluate()
        self.assertEqual(set(account), set(self.decisions))
        self.assertEqual(account["one"]["outcome"], "delivered")
        self.assertTrue(all(r["resume"] and r["owner"] for r in account.values()))
        del self.results["two"]
        with self.assertRaisesRegex(ValueError, "Recovery coverage"):
            self.evaluate()

    def test_step_writes_the_account_and_names_each_outcome(self):
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            step = {"status": "completed", "output": {"data": self.results}}
            (root / "state.json").write_text(json.dumps({"step_results": {"check-returns": step}}))
            (root / "plan.json").write_text(json.dumps({"decisions": self.decisions}))
            (root / "facts.json").write_text(json.dumps(self.facts))
            done = subprocess.run([str(FLOW), "account-cycle", scratch], capture_output=True, text=True)
            self.assertEqual(done.returncode, 0, done.stderr)
            account = json.loads((root / "continuations.json").read_text())
            self.assertEqual(account, self.evaluate())
            summary = json.loads(done.stdout)
            self.assertEqual(summary["continuations"], sorted(self.decisions))
            self.assertEqual(set(summary["actions"]) | set(summary["recorded"]), set(self.decisions))
            self.assertLessEqual({"one", "two"}, set(summary["actions"]))
            (root / "state.json").write_text(json.dumps({"step_results": {}}))
            refused = subprocess.run([str(FLOW), "account-cycle", scratch], capture_output=True, text=True)
            self.assertEqual((refused.returncode, refused.stderr.strip()), (1, "Recovery coverage"))

    def test_a_cycle_of_waits_is_refused_after_its_account_is_written(self):
        waits = {
            run: {**{key: value for key, value in row.items() if key != "delivery"},
                  "wait": {"kind": "dependency", "operation": "read input", "evidence": "missing"}}
            for run, row in self.results.items()
        }
        lanes = {PROJECT: {"lanes": {".": [{
            "run_id": "one", "state": "blocked", "updated": "2026-12-01T00:00:00+00:00", "work_unit": "a:T001"}]}}}
        with tempfile.TemporaryDirectory() as scratch:
            runs = Path(scratch)
            for index, status in enumerate(("completed", "running")):
                run = runs / f"0000000{index}"
                run.mkdir()
                (run / "openmath-lanes.json").write_text(json.dumps(lanes))
                (run / "state.json").write_text(json.dumps({
                    "run_id": run.name, "workflow_id": "openmath-orchestrator", "status": status,
                    "created_at": f"2026-12-20T0{index}:00:00+00:00", "updated_at": f"2026-12-20T0{index}:00:00+00:00",
                    "step_results": {"check-returns": {"status": "completed", "output": {"data": waits}}}}))
            (run / "plan.json").write_text(json.dumps({"decisions": self.decisions}))
            (run / "facts.json").write_text(json.dumps(self.facts))
            stalled = subprocess.run([str(FLOW), "account-cycle", run], capture_output=True, text=True)
            self.assertEqual(stalled.returncode, 1, stalled.stdout)
            self.assertIn("Stalled cycle", stalled.stderr)
            self.assertLessEqual(set(self.decisions), set(json.loads((run / "continuations.json").read_text())))
            lanes[PROJECT]["lanes"]["."][0]["updated"] = "2026-12-20T00:30:00+00:00"
            (run / "openmath-lanes.json").write_text(json.dumps(lanes))
            advanced = subprocess.run([str(FLOW), "account-cycle", run], capture_output=True, text=True)
            self.assertEqual(advanced.returncode, 0, advanced.stderr)

    def test_the_monitor_result_names_the_runs_that_answer_each_violation(self):
        hold = {"property": "dead_hold", "run": "aaaa1111", "unit": "specs/010-a:T001", "project": "o/p"}
        stall = {"property": "stalled_cycle", "run": "cccc3333", "unit": "cccc3333"}
        design = {"workflow": "workflow-design", "work_unit": "design:specs/001-b:aaaa1111", "alive": True,
                  "project": "dzackgarza/ai", "run_id": "dddd4444", "moved": True}
        remedy = {"workflow": "systemic-investigation", "work_unit": "prerequisite:planning:specs/010-a:T001",
                  "alive": True, "project": "o/p", "run_id": "eeee5555", "moved": False}
        redesign = {**design, "work_unit": "design:specs/001-b:cccc3333"}
        self.facts["monitor"] = [hold, stall]
        self.decisions["monitor"] = {
            "key": "monitor", "repository": "dzackgarza/ai", "checkout": ".", "kind": "work", "work": "repair"}
        work = {"monitor": {"outcome": "done", "evidence": "still stuck, see /x/.specify/workflows/runs/"}}

        def answer(*runs):
            return decide("account-cycle", {
                "plan": {"decisions": self.decisions}, "facts": self.facts, "checked": {}, "work": work,
                "returns": self.results, "runs": list(runs)})

        for runs, missing in (((), "aaaa1111"), ((design, redesign), "aaaa1111"), ((remedy, redesign), "aaaa1111"),
                              ((design, remedy), "cccc3333"), (({**design, "alive": False}, remedy, redesign), "aaaa1111"),
                              ((design, {**remedy, "alive": False}, redesign), "aaaa1111"),
                              ((design, {**remedy, "project": "o/other"}, redesign), "aaaa1111")):
            with self.subTest(runs=runs), self.assertRaisesRegex(ValueError, missing):
                answer(*runs)
        self.assertEqual(answer(design, remedy, redesign)["monitor"]["outcome"], "performed")

    def test_an_owner_pause_reserves_a_hold(self):
        paused = next(key for key, row in self.decisions.items() if row["kind"] == "wait")
        self.decisions[paused] = {**self.decisions[paused], "run_id": paused,
                                  "wait": {"kind": "owner_pause", "evidence": "the owner paused it"}}
        self.facts["monitor"] = [
            {"property": "dead_hold", "run": paused, "unit": "u", "project": "o/p"},
            {"property": "dead_hold", "run": "aaaa1111", "unit": "v", "project": "o/p"}]
        self.decisions["monitor"] = {
            "key": "monitor", "repository": "dzackgarza/ai", "checkout": ".", "kind": "work", "work": "repair"}
        work = {"monitor": {"outcome": "done", "evidence": "none"}}
        with self.assertRaises(ValueError) as refused:
            self.account({"decisions": self.decisions}, self.facts, {}, work, self.results)
        self.assertIn("aaaa1111", str(refused.exception))
        self.assertNotIn(f"dead_hold {paused}", str(refused.exception))

    def test_only_a_run_that_moved_in_the_cycle_is_progress(self):
        waits = {run: {**{key: value for key, value in row.items() if key != "delivery"},
                       "wait": {"kind": "dependency", "operation": "read input", "evidence": "missing"}}
                 for run, row in self.results.items()}
        self.facts["monitor"] = [{"property": "stalled_cycle", "run": "cccc3333", "unit": "cccc3333"}]
        self.decisions["monitor"] = {
            "key": "monitor", "repository": "dzackgarza/ai", "checkout": ".", "kind": "work", "work": "repair"}
        lanes = json.dumps({PROJECT: {"lanes": {".": []}}})
        with tempfile.TemporaryDirectory() as scratch:
            named = Path(scratch) / "ai/.specify/workflows/runs/dddd4444/state.json"
            named.parent.mkdir(parents=True)
            runs = Path(scratch) / "cycles"
            for index, status in enumerate(("completed", "running")):
                run = runs / f"0000000{index}"
                run.mkdir(parents=True)
                (run / "openmath-lanes.json").write_text(lanes)
                (run / "state.json").write_text(json.dumps({
                    "run_id": run.name, "workflow_id": "openmath-orchestrator", "status": status,
                    "created_at": (datetime.now(UTC) - timedelta(hours=2 - index)).isoformat(),
                    "updated_at": (datetime.now(UTC) - timedelta(hours=2 - index)).isoformat(),
                    "step_results": {"check-returns": {"status": "completed", "output": {"data": waits}}}}))
            (run / "plan.json").write_text(json.dumps({"decisions": self.decisions}))
            (run / "facts.json").write_text(json.dumps(self.facts))
            (run / "work.json").write_text(json.dumps({"monitor": {"outcome": "done", "evidence": f"Started {named}."}}))

            def close(updated, status="running", **inputs):
                named.write_text(json.dumps({
                    "run_id": "dddd4444", "workflow_id": "workflow-design", "status": status,
                    "updated_at": updated.isoformat(),
                    "inputs": {"work_unit": "design:specs/001-b:cccc3333", **inputs}}))
                return subprocess.run([str(FLOW), "account-cycle", run], capture_output=True, text=True)

            now = datetime.now(UTC)
            self.assertIn("Stalled cycle", close(now - timedelta(hours=3)).stderr)
            self.assertIn("cccc3333", close(now - timedelta(hours=30)).stderr)
            self.assertIn("cccc3333", close(now, "completed").stderr)
            self.assertIn("cccc3333", close(now, block_reason="missing input").stderr)
            moved = close(now)
            self.assertEqual(moved.returncode, 0, moved.stderr)
            named.unlink()
            absent = subprocess.run([str(FLOW), "account-cycle", run], capture_output=True, text=True)
            self.assertIn("cccc3333", absent.stderr)

    def test_stale_and_borrowed_evidence(self):
        for k in ("work_unit", "holder", "step", "updated", "repository", "checkout", "delivery"):
            with self.subTest(k=k), patch.dict(self.results["two"], {k: "id/one"}):
                with self.assertRaises(ValueError):
                    self.evaluate()

    def test_missing_lane_or_repository(self):
        with patch.dict(self.decisions):
            del self.decisions["onelater"]
            with self.assertRaisesRegex(ValueError, "no current disposition"):
                self.evaluate()
        self.facts["repositories"]["absent"] = {"allocation": "tree_error"}
        with self.assertRaisesRegex(ValueError, "Unaccounted repository"):
            self.evaluate()

    def test_refusal_is_not_a_dispatch(self):
        del self.results["one"]["delivery"]
        self.results["one"]["wait"] = {"kind": "dependency", "operation": "read input", "evidence": "missing"}
        self.assertEqual(self.evaluate()["one"]["outcome"], "paused")
        self.results["one"]["delivery"] = "a"
        with self.assertRaises(ValueError):
            self.evaluate()

    def test_historical_bypass_in_every_observation_order(self):
        runs = ["d83af3d9", "05306e39", "d78df40b"]
        observed = fleet(PROJECT)
        observed["repositories"][PROJECT]["head"]["run_ids"] = [runs[0]]
        rows = [lane(PROJECT, run, f"T00{i+1}", holder="a" if i == 0 else "b")
                for i, run in enumerate(runs)]
        rows[0].update(state="blocked", block="missing input")
        for order in itertools.permutations(rows):
            observed["lanes"] = list(order)
            for candidate in runs[1:]:
                self.assertFalse(authorized(runs[0], candidate, False, False, False, False))
            selected, error = decide("admitted-lane", {
                "repository": observed["repositories"][PROJECT], "lanes": list(order)})
            self.assertFalse(error)
            self.assertEqual(selected["run_id"], runs[0])

    def test_multiple_new_qual_assignments_refused(self):
        self.decisions["onelater"].update(kind="send", work_unit="T003")
        with self.assertRaisesRegex(ValueError, "Multiple active"):
            self.evaluate()

    def test_refusal_continuation_tracks_exact_occurrence(self):
        row = self.results["one"]
        row.pop("delivery")
        row["wait"] = {"kind": "dependency", "operation": "read input", "evidence": "missing"}
        with tempfile.TemporaryDirectory() as scratch:
            root = Path(scratch)
            for n in range(2):
                path = root / str(n)
                path.mkdir()
                (path / "continuations.json").write_text(json.dumps(self.evaluate()))
            self.facts["recurring"] = recorded("recurring", root / "new")
            self.assertEqual(set(self.facts["recurring"]), {"one"})
            actions = operations(self.facts)
            self.assertEqual(actions["one"]["kind"], "work")
            self.assertEqual(actions["two"]["kind"], "recover")
            self.facts["recurring"]["one"]["updated"] = "obsolete"
            self.assertEqual(operations(self.facts)["one"]["kind"], "recover")

    def test_all_finite_guards(self):
        for flags in itertools.product([False, True], repeat=5):
            delivered = decide("delivered", dict(zip(
                ("eligible", "success", "exactHolder", "received", "message"), flags)))
            self.assertEqual(delivered, all(flags))
            a, b, c, d = flags[:4]
            self.assertEqual(can_resume(a,b,c,d), a and b and not (c or d))
            for x,y in (("a","a"), ("a","b"), ("","")):
                self.assertEqual(authorized(x,y,a,b,c,d), bool(x) and x == y and not any(flags[:4]))


if __name__ == "__main__":
    unittest.main()
