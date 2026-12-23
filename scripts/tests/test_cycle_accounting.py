"""Offline checks on emitted data predicates. No workflow, shell, agent or provider."""
import ast
import itertools
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import yaml

WORKFLOWS = Path(__file__).resolve().parents[2] / "spec-kit/workflows"
sys.path.insert(0, str(WORKFLOWS))
from ordered_head import ordered_head
from test_openmath_ordered_actions import PROJECT, fleet, lane, operations, policy


def pure_gate():
    document = yaml.safe_load((WORKFLOWS / "openmath-orchestrator.yml").read_bytes())
    source, = [step["run"] for step in document["steps"] if step["id"] == "cycle-action-evidence"]
    module = ast.parse(source.split("\n", 1)[1].rsplit("\nPYTHON", 1)[0])
    gate, = [node for node in module.body if isinstance(node, ast.FunctionDef)
             and node.name == "account_cycle"]
    rules, = [node for node in module.body if isinstance(node, ast.Assign)
              and isinstance(node.targets[0], ast.Name) and node.targets[0].id == "allowed"]
    scope = {"allowed": ast.literal_eval(rules.value)}
    exec(compile(ast.Module([gate], []), "<pure coverage predicate>", "exec"), scope)
    return scope["account_cycle"]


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
        self.enterContext(patch("subprocess.Popen", side_effect=AssertionError("unexpected external command")))
        self.account = pure_gate()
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
        with self.assertRaisesRegex(SystemExit, "Recovery coverage"):
            self.evaluate()

    def test_stale_and_borrowed_evidence(self):
        for k in ("work_unit", "holder", "step", "updated", "repository", "checkout", "delivery"):
            with self.subTest(k=k), patch.dict(self.results["two"], {k: "id/one"}):
                with self.assertRaises(SystemExit):
                    self.evaluate()

    def test_missing_lane_or_repository(self):
        with patch.dict(self.decisions):
            del self.decisions["onelater"]
            with self.assertRaisesRegex(SystemExit, "no current disposition"):
                self.evaluate()
        self.facts["repositories"]["absent"] = {"allocation": "tree_error"}
        with self.assertRaisesRegex(SystemExit, "Unaccounted repository"):
            self.evaluate()

    def test_refusal_is_not_a_dispatch(self):
        del self.results["one"]["delivery"]
        self.results["one"]["wait"] = {"kind": "dependency", "operation": "read input", "evidence": "missing"}
        self.assertEqual(self.evaluate()["one"]["outcome"], "paused")
        self.results["one"]["delivery"] = "a"
        with self.assertRaises(SystemExit):
            self.evaluate()

    def test_historical_bypass_in_every_observation_order(self):
        # Reduced projections of the blocked T001 followed by T002 and T003.
        # Distinct provider run IDs and arbitrary return order cannot change the owner.
        runs = ["d83af3d9", "05306e39", "d78df40b"]
        observed = fleet(PROJECT)
        observed["repositories"][PROJECT]["head"]["run_ids"] = [runs[0]]
        rows = [lane(PROJECT, run, f"T00{i+1}", holder="a" if i == 0 else "b")
                for i, run in enumerate(runs)]
        rows[0].update(state="blocked", block="missing input")
        for order in itertools.permutations(rows):
            observed["lanes"] = list(order)
            for candidate in runs[1:]:
                self.assertFalse(policy.authorized(runs[0], candidate, False, False, False, False))
            selected, error = policy.admitted_lane(observed["repositories"][PROJECT], list(order))
            self.assertFalse(error)
            self.assertEqual(selected["run_id"], runs[0])
            self.assertEqual(ordered_head([("T001", False), ("T002", False), ("T003", False)]), "T001")

    def test_multiple_new_qual_assignments_refused(self):
        # Historical cycle 169d3f5a, reduced to the multiple-send violation.
        self.decisions["onelater"].update(kind="send", work_unit="T003")
        with self.assertRaisesRegex(SystemExit, "Multiple active"):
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
            self.facts["recurring"] = policy.recurring_obstacles(root / "new")
            self.assertEqual(set(self.facts["recurring"]), {"one"})
            actions = operations(self.facts)
            self.assertEqual(actions["one"]["kind"], "work")
            self.assertEqual(actions["two"]["kind"], "recover")
            self.facts["recurring"]["one"]["updated"] = "obsolete"
            self.assertEqual(operations(self.facts)["one"]["kind"], "recover")

    def test_all_finite_guards(self):
        for flags in itertools.product([False, True], repeat=5):
            self.assertEqual(policy.delivery(*flags), all(flags))
            a, b, c, d = flags[:4]
            self.assertEqual(policy.can_resume(a,b,c,d), a and b and not (c or d))
            for x,y in (("a","a"), ("a","b"), ("","")):
                self.assertEqual(policy.authorized(x,y,a,b,c,d), bool(x) and x == y and not any(flags[:4]))


if __name__ == "__main__":
    unittest.main()
