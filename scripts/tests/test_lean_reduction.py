import shutil
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

from lean_actions import Decomposition, check_reduction

PROJECT = Path(__file__).resolve().parent / "fixtures/reduction"


class ReductionCheckTest(unittest.TestCase):
    def check(self, name, reduction, children):
        directory = PROJECT / ".lake/reduction-test" / name
        shutil.rmtree(directory, ignore_errors=True)
        directory.mkdir(parents=True)
        decomposition = Decomposition.model_validate({
            "reduction": reduction,
            "children": [{"basis": "formal", "proposition": child} for child in children],
        })
        return check_reduction(PROJECT, "Fix.Sol", "Fix.P", decomposition, directory, "0" * 40)

    def test_children_that_imply_the_proposition_are_a_checked_reduction(self):
        result = self.check("valid", "Fix.reduce", ["Fix.C1", "Fix.C2"])
        self.assertTrue(result.checked, result)
        self.assertEqual(result.children, ["Fix.C1", "Fix.C2"])

    def test_reduction_that_rests_on_sorry_is_rejected(self):
        result = self.check("sorry", "Fix.cheat", ["Fix.C1"])
        self.assertFalse(result.checked, result)
        self.assertIn("sorryAx", result.axioms)

    def test_theorem_of_another_proposition_is_rejected(self):
        result = self.check("wrong-type", "Fix.wrong", ["Fix.C1"])
        self.assertFalse(result.checked, result)


if __name__ == "__main__":
    unittest.main()
