import csv
import importlib.util
import unittest
from pathlib import Path

INVARIANTS = Path(__file__).resolve().parents[2] / "spec-kit/workflows/invariants"
SOURCE = "def first (n : Nat) : Nat := n\n\nprivate def second : Nat := first 2\n\npartial def Kind.third : Nat := 3\n"


def load(name):
    spec = importlib.util.spec_from_file_location(name, INVARIANTS / f"{name}.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


review, record = load("review"), load("record")


def row(function, covered_by, line="", severity="", text="", law=""):
    return {
        "function": function,
        "line": line,
        "severity": severity,
        "covered_by": covered_by,
        "property": text,
        "law": law,
    }


NEW = row("first", "new", "def first (n : Nat) : Nat := n", "minor", "For each n the result is n.", "L4 L5")


class ReviewTables(unittest.TestCase):
    def test_only_functions_that_no_entry_about_the_module_names_are_asked_for(self):
        entries = [
            {"statement": "Small.first returns n", "merged_from": ""},
            {"statement": "Other.second is even", "merged_from": ""},
            {"statement": "Small.third is odd", "merged_from": "reviews/small.tsv line 2"},
        ]
        functions = review.functions_of(SOURCE)
        self.assertEqual(functions, ["first", "second", "Kind.third"])
        self.assertEqual(review.unnamed("Small", functions, entries), ["second", "Kind.third"])
        self.assertEqual(review.part(functions, "first", "second"), ["first", "second"])
        with self.assertRaises(SystemExit):
            review.part(functions, "first", "absent")

    def test_a_table_answers_for_each_wanted_function_and_quotes_the_source(self):
        self.assertEqual(review.defects(SOURCE, [NEW], set(), ["first"]), [])
        self.assertEqual(review.defects(SOURCE, [NEW], set(), ["first", "second"]), ["second has no row."])
        self.assertEqual(len(review.defects(SOURCE, [NEW], set())), 2)
        for change in ({"line": "def first := n"}, {"severity": "high"}, {"law": "L19"}, {"covered_by": "W1-001"}):
            self.assertEqual(len(review.defects(SOURCE, [NEW | change], set(), ["first"])), 1, change)
        without = {name: value for name, value in NEW.items() if name != "law"}
        self.assertEqual(review.defects(SOURCE, [without], set(), ["first"]), [])

    def test_a_new_property_enters_the_list_once(self):
        with (INVARIANTS.parents[2] / "specs/051-workflow-invariants/invariants.tsv").open(newline="") as source:
            fields = next(csv.reader(source, delimiter="\t", quoting=csv.QUOTE_NONE))
        rows = [dict.fromkeys(fields, "") | {"id": "R-007"}]
        found = [row("second", "none", text="Only a message reads the result."), NEW]
        for _ in range(2):
            record.entered(rows, fields, "small", "Small", found)
        self.assertEqual([one["id"] for one in rows], ["R-007", "R-008"])
        entry = rows[1]
        self.assertEqual(list(entry), fields)
        self.assertEqual(
            [entry[name] for name in ("law", "mark", "reason", "program", "statement", "merged_from")],
            ["L4 L5", "open", "not-stated", "Small.first", NEW["property"], "reviews/small.tsv line 3"],
        )


if __name__ == "__main__":
    unittest.main()
