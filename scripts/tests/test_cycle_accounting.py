"""Offline checks on emitted data predicates. No workflow, shell, agent or provider."""
import itertools
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch


WORKFLOWS = Path(__file__).resolve().parents[2] / "spec-kit/workflows"
sys.path.insert(0, str(WORKFLOWS))
from test_openmath_ordered_actions import PROJECT, fleet, lane, only_decisions, operations, policy, recorded, authorized, can_resume


def account_cycle(plan, facts, checked, work, returns):
    return policy.flow.decide("account-cycle", {
        "plan": plan, "facts": facts, "checked": checked, "work": work, "returns": returns,
    })


class SyntaxTest(unittest.TestCase):
    def test_compiler_rejects_nested_program_syntax_before_publication(self):
        import runpy
        validate = runpy.run_path(str(WORKFLOWS / "formal/build.py"))["validate_programs"]
        for text, exc in (
            ("if true; then", SystemExit),
            ("python3 - <<'PY'\nfor i in []:\npass\nPY", IndentationError),
        ):
            bad = {"id": "program", "type": "shell", "run": text}
            with self.assertRaises(exc):
                validate("fixture", [{"id": "outer", "type": "if", "then": [bad]}])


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
            done = subprocess.run([str(policy.flow.FLOW), "account-cycle", scratch], capture_output=True, text=True)
            self.assertEqual(done.returncode, 0, done.stderr)
            account = json.loads((root / "continuations.json").read_text())
            self.assertEqual(account, self.evaluate())
            summary = json.loads(done.stdout)
            self.assertEqual(summary["continuations"], sorted(self.decisions))
            self.assertEqual(set(summary["actions"]) | set(summary["recorded"]), set(self.decisions))
            self.assertLessEqual({"one", "two"}, set(summary["actions"]))
            (root / "state.json").write_text(json.dumps({"step_results": {}}))
            refused = subprocess.run([str(policy.flow.FLOW), "account-cycle", scratch], capture_output=True, text=True)
            self.assertEqual((refused.returncode, refused.stderr.strip()), (1, "Recovery coverage"))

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
            selected, error = policy.flow.decide("admitted-lane", {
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
            delivered = policy.flow.decide("delivered", dict(zip(
                ("eligible", "success", "exactHolder", "received", "message"), flags)))
            self.assertEqual(delivered, all(flags))
            a, b, c, d = flags[:4]
            self.assertEqual(can_resume(a,b,c,d), a and b and not (c or d))
            for x,y in (("a","a"), ("a","b"), ("","")):
                self.assertEqual(authorized(x,y,a,b,c,d), bool(x) and x == y and not any(flags[:4]))


if __name__ == "__main__":
    unittest.main()
