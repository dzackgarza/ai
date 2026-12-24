import json
import shutil
import subprocess
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
PROJECT = Path(__file__).resolve().parent / "fixtures/reduction"


class ReductionCheckTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        subprocess.run(["lake", "build"], cwd=PROJECT, capture_output=True, check=True)

    def check(self, name, reduction, children):
        directory = PROJECT / ".lake/reduction-test" / name
        shutil.rmtree(directory, ignore_errors=True)
        directory.mkdir(parents=True)
        asked = {
            "project": str(PROJECT), "solution_module": "Fix.Sol", "proposition": "Fix.P",
            "decomposition": {
                "reduction": reduction,
                "children": [{"basis": "formal", "proposition": child} for child in children],
            },
            "directory": str(directory), "revision": "0" * 40,
        }
        done = subprocess.run(
            [str(FLOW), "speckit", "read", "check-reduction"], input=json.dumps(asked), capture_output=True,
            text=True, check=True,
        )
        return json.loads(done.stdout)

    def test_children_that_imply_the_proposition_are_a_checked_reduction(self):
        result = self.check("valid", "Fix.reduce", ["Fix.C1", "Fix.C2"])
        self.assertTrue(result["checked"], result)
        self.assertEqual(result["children"], ["Fix.C1", "Fix.C2"])

    def test_reduction_that_rests_on_sorry_is_rejected(self):
        result = self.check("sorry", "Fix.cheat", ["Fix.C1"])
        self.assertFalse(result["checked"], result)
        self.assertIn("sorryAx", result["axioms"])

    def test_theorem_of_another_proposition_is_rejected(self):
        result = self.check("wrong-type", "Fix.wrong", ["Fix.C1"])
        self.assertFalse(result["checked"], result)

    def test_a_child_that_is_the_proposition_itself_is_no_reduction(self):
        self.assertFalse(self.check("self", "Fix.self", ["Fix.P"])["checked"])
        self.assertFalse(self.check("alias", "Fix.self", ["Fix.Alias"])["checked"])

    def test_false_is_no_child(self):
        self.assertFalse(self.check("false", "Fix.absurdity", ["False"])["checked"])


if __name__ == "__main__":
    unittest.main()
