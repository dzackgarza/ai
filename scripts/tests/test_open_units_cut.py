"""open_units_cut.py on a small Lean library, with real Git and Lean."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
PROGRAM = ROOT / "scripts/open_units_cut.py"

MILESTONE = """# v1

## T001: State facts about doubling
Role: formalization
Prerequisites: none
Paths: LeanCategories/Doubling.lean, LeanCategories/All.lean
Requirements: FR-001

### Write
New file, namespace `LeanCategories.Doubling`, importing `LeanCategories.Start`.

```lean
/-- Twice a number. -/
def double (n : Nat) : Nat := start n + n
theorem double_zero : double 0 = 0   -- by evaluation
theorem double_mono {a b : Nat} (h : a ≤ b) :
    let c : Nat := double b
    double a ≤ c
theorem double_pos {a : Nat}  (h : 0 < a) :  0 < double a
theorem half_double (n : Nat) : half (double n) = n
theorem start_again (n : Nat) : start n = n
def pick (n : Nat) : Fin (n + 2)
theorem pick_small (n : Nat) : (pick n).val < n + 2
theorem value_one : D 1 = 2
```

In `value_one` the letter `D` stands for `double`. `double_pos` follows from `double_mono`.

### Accept
`just test-file LeanCategories/Doubling.lean` exits 0.
"""

LATER = """
## T005: State more facts
Role: formalization
Prerequisites: T001
Paths: LeanCategories/Doubling/Later.lean, LeanCategories/All.lean
Requirements: FR-001

### Write
Same namespace, importing the file of T001.

```lean
structure Frame where
  low : Nat
  small : low < 1
def frame : Frame
def two (n : Nat) : Nat := double (double n)
theorem two_mono {a b : Nat} (h : a ≤ b) : double_mono h = double_mono h ∧ two a ≤ two b
theorem zero_again : two 0 = 0
def gap (n : Nat) : Nat := half n
theorem gap_zero : gap 0 = 0
def some_double : { n : Nat // 0 < double n } := ⟨1, double_pos Nat.one_pos⟩
def some_sum : Nat := some_double.val + some_double.val
theorem some_sum_val : some_sum = 2
theorem some_double_val : some_double.val = 1
```

### Accept
`just test-file LeanCategories/Doubling/Later.lean` exits 0.
"""

INTERFACE = """# Interface

## Doubles (T001)

`start` changes its text here. The proof of `Pair.sum_start` starts from `Pair.sum_mk`.

```lean
def start (n : Nat) : Nat := n + 0
structure Pair where
  left : Nat
  right : Nat
namespace Pair
def sum (p : Pair) : Nat := p.left + p.right
theorem sum_mk (a b : Nat) : sum ⟨a, b⟩ = a + b
theorem sum_start (a : Nat) : sum ⟨a, 0⟩ = a
theorem started (a : Nat) : start a = a
end Pair
```
"""

TASKS = """https://github.com/o/r/issues/1

### Unit 1: T001

Paths: `LeanCategories/Doubling.lean`

- [ ] T001 id = "T001"
    order = 0
    prerequisites = []
    Agent: frontier.
"""


class OpenUnitsCutTest(unittest.TestCase):
    def setUp(self) -> None:
        held = tempfile.TemporaryDirectory()
        self.addCleanup(held.cleanup)
        self.root = Path(held.name)
        self.feature = self.root / "specs/001-doubling"
        for path, text in {
            "lean-toolchain": (ROOT / "spec-kit/workflows/formal/lean-toolchain").read_text(),
            "lakefile.toml": 'name = "fixture"\n[[lean_lib]]\nname = "LeanCategories"\n',
            ".gitignore": ".lake\nlake-manifest.json\n",
            "LeanCategories/Start.lean": "module\n\n@[expose] public section\n\ndef start (n : Nat) : Nat := n\n"
            "theorem start_eq (n : Nat) : start n = n := rfl\n",
            "specs/001-doubling/records/v1.md": MILESTONE,
            "specs/001-doubling/tasks.md": TASKS,
        }.items():
            (self.root / path).parent.mkdir(parents=True, exist_ok=True)
            (self.root / path).write_text(text)
        self.run_in("git", "init", "-q", "-b", "main")
        self.run_in("git", "add", ".")
        self.run_in("git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", "commit", "-qm", "plan")

    def run_in(self, *command: str) -> str:
        env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull}
        got = subprocess.run(command, cwd=self.root, env=env, check=False, capture_output=True, text=True)
        self.assertEqual(got.returncode, 0, got.stdout + got.stderr)
        return got.stdout

    def cut(self, *more: str) -> dict:
        return json.loads(self.run_in(sys.executable, str(PROGRAM), "specs/001-doubling/records/v1.md", "T001", *more))

    def test_each_statement_becomes_one_unit_and_the_rest_has_a_reason(self) -> None:
        made = self.cut("--write")
        self.assertEqual(made["units"], {"T002": "double_zero", "T003": "double_mono", "T004": "double_pos"})
        self.assertEqual(made["definitions"], ["double"])
        why = made["left out"]
        self.assertEqual(set(why), {"half_double", "start_again", "pick", "pick_small", "value_one"})
        self.assertIn("Lean does not accept", why["half_double"])
        self.assertIn("on main already, as `start_eq`", why["start_again"])
        self.assertIn("more than one", why["pick"])
        self.assertIn("uses `pick`", why["pick_small"])

        self.assertEqual(self.run_in("git", "status", "--short", "-uall").split("\n")[:-1], [
            " M specs/001-doubling/records/v1.md", " M specs/001-doubling/tasks.md", "?? LeanCategories/Doubling/Basic.lean",
            *(f"?? specs/001-doubling/records/units/T00{n}.md" for n in (2, 3, 4))])
        record = (self.feature / "records/units/T004.md").read_text()
        self.assertIn("public import LeanCategories.Doubling.DoubleMono\n", record)
        self.assertIn("theorem double_pos {a : Nat} (h : 0 < a) : 0 < double a := by\n  -- to prove", record)
        tasks = (self.feature / "tasks.md").read_text()
        self.assertIn('id = "T004"\n    order = 2\n    prerequisites = ["T003"]', tasks)
        self.assertIn('id = "T001"\n    order = 3\n    prerequisites = ["T002", "T003", "T004"]', tasks)
        self.assertIn("- `pick` is not cut: ", (self.feature / "records/v1.md").read_text())

    def test_a_section_with_one_more_statement_is_cut_again_for_that_statement_only(self) -> None:
        self.cut("--write")
        record = self.feature / "records/v1.md"
        record.write_text(record.read_text().replace("theorem half_double", "theorem double_one : double 1 = 2\ntheorem half_double"))
        (self.root / "fields.toml").write_text(
            'imports = ["LeanCategories.Doubling.Basic"]\nfolder = "LeanCategories/Doubling/More"\n')
        made = self.cut("--fields", "fields.toml", "--write")
        self.assertEqual(made["units"], {"T005": "double_one"})
        self.assertEqual(made["left out"]["double_mono"], "This statement has a record already, T003.")
        self.assertNotIn("`double_mono` is not cut", record.read_text())

    def test_a_proof_of_the_unit_passes_the_check_of_the_record_and_a_gap_does_not(self) -> None:
        self.cut("--write")
        record = (self.feature / "records/units/T002.md").read_text()
        text = record.partition("```lean\n")[2].partition("```")[0]
        check = "lake env lean --stdin" + record.partition("lake env lean --stdin")[2].partition("```")[0]
        path = self.root / "LeanCategories/Doubling/DoubleZero.lean"
        for proof, accepted in (("rfl", True), ("sorry", False)):
            path.write_text(text.replace("-- to prove", proof))
            self.run_in("lake", "build", "-q", "LeanCategories.Doubling.DoubleZero")
            got = subprocess.run(["bash", "-c", check], cwd=self.root, check=False, capture_output=True, text=True)
            self.assertEqual((got.returncode == 0, "accepted" in got.stdout), (accepted, accepted), got.stdout + got.stderr)

    def test_a_value_given_in_the_fields_is_cut_and_nothing_is_written_without_write(self) -> None:
        (self.root / "fields.toml").write_text(
            'noncomputable = ["pick"]\n[reads]\nvalue = { D = "double" }\n[body]\npick = "0"\n[leave]\ndouble_zero = "It is a test."\n')
        made = self.cut("--fields", "fields.toml")
        self.assertIn("pick", made["definitions"])
        self.assertIn("pick_small", made["units"].values())
        self.assertIn("\nnoncomputable def pick (n", made["files"]["LeanCategories/Doubling/Basic.lean"])
        self.assertEqual(made["left out"]["double_zero"], "It is a test.")
        self.assertIn("value_one", made["units"].values())
        self.assertEqual(self.run_in("git", "status", "--short", "-uall"), "?? fields.toml\n")

    def test_the_file_of_a_statement_without_a_name_stays_when_the_section_is_cut_again(self) -> None:
        record = self.feature / "records/v1.md"
        record.write_text(record.read_text().replace("theorem half_double", "instance : Nonempty (Fin (double 1))\ntheorem half_double"))
        self.cut("--write")
        path = next(p for p in (self.feature / "records/units").glob("*.md") if "Nonempty" in p.read_text())
        text = path.read_text().partition("```lean\n")[2].partition("```")[0].replace("by\n  -- to prove", "⟨⟨0, by decide⟩⟩")
        done = self.root / path.read_text().partition("Create `")[2].partition("`")[0]
        done.write_text(text)
        tasks = self.feature / "tasks.md"
        tasks.write_text(tasks.read_text().replace(f"- [ ] {path.stem} ", f"- [x] {path.stem} "))
        self.run_in("git", "add", ".")
        self.run_in("git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", "commit", "-qm", "unit")
        (self.root / "fields.toml").write_text(
            'imports = ["LeanCategories.Doubling.Basic"]\nfolder = "LeanCategories/Doubling"\n')
        self.assertEqual(self.cut("--fields", "fields.toml")["units"], {})
        self.assertEqual(done.read_text(), text)

    def test_an_open_field_inside_braces_is_a_gap(self) -> None:
        record = self.feature / "records/v1.md"
        record.write_text(record.read_text().replace("theorem half_double",
            "def small : { n : Nat // n < double 1 } := id\n    { val := 0\n      property := _\n    }\ntheorem half_double"))
        self.assertIn("small", self.cut()["units"].values())

    def test_a_local_instance_of_the_section_stands_before_each_statement(self) -> None:
        start = self.root / "LeanCategories/Start.lean"
        start.write_text(start.read_text() + "class Unit' (α : Type) where\n  one : α\n@[reducible] def unitOfNat : Unit' Nat := ⟨1⟩\n")
        record = self.feature / "records/v1.md"
        record.write_text(record.read_text().replace("importing `LeanCategories.Start`.", "importing `LeanCategories.Start`. "
            "Use `attribute [local instance] unitOfNat`.").replace("theorem half_double", "theorem double_unit : double Unit'.one = 2\ntheorem half_double"))
        made = self.cut()
        self.assertIn("double_unit", made["units"].values())
        self.assertIn("\nattribute [local instance] unitOfNat\n", made["files"]["LeanCategories/Doubling/DoubleUnit.lean"])
        (self.root / "fields.toml").write_text("attributes = []\n")
        self.assertIn("Lean does not accept", self.cut("--fields", "fields.toml")["left out"]["double_unit"])

    def test_a_block_inside_a_list_is_cut_like_one_at_the_margin(self) -> None:
        made = self.cut()
        record = self.feature / "records/v1.md"
        head, block, tail = record.read_text().partition(MILESTONE.partition("New file")[2].partition("### Accept")[0].strip())
        inside = "\n".join(f"   {line}" if line else line for line in block.split("\n"))
        record.write_text(head + inside + tail)
        self.assertEqual(self.cut(), made)

    def test_a_later_section_builds_on_the_units_of_an_earlier_one(self) -> None:
        self.cut("--write")
        record, tasks = self.feature / "records/v1.md", self.feature / "tasks.md"
        record.write_text(record.read_text() + LATER)
        tasks.write_text(tasks.read_text() + TASKS.partition("\n\n")[2].replace("Unit 1", "Unit 9").replace("T001", "T005"))
        (self.root / "fields.toml").write_text('[body]\nframe = "where\\n  low := 0\\n  small := by\\n    -- to prove"\n')
        made = json.loads(self.run_in(
            sys.executable, str(PROGRAM), "specs/001-doubling/records/v1.md", "T005", "--fields", "fields.toml"))
        self.assertEqual(sorted(made["units"].values()), ["frame", "some_double_val", "some_sum_val", "two_mono", "zero_again"])
        self.assertEqual(made["left out"]["gap_zero"], "It uses `gap`, which is left out.")
        files = made["files"]
        self.assertNotIn("DoubleMono", files["LeanCategories/Doubling/Later/Basic.lean"])
        named = {name: "DoubleMono" in files[f"LeanCategories/Doubling/Later/{file}.lean"]
                 for name, file in {"frame": "Frame", "two_mono": "TwoMono", "zero_again": "ZeroAgain"}.items()}
        with_its_definitions = files["LeanCategories/Doubling/Later/SomeSumVal.lean"]
        places = [with_its_definitions.index(one) for one in ("def some_double", "def some_sum", "theorem some_sum_val")]
        self.assertEqual(places, sorted(places))
        self.assertNotIn("def some_double", files["LeanCategories/Doubling/Later/SomeDoubleVal.lean"])
        self.assertEqual(named, {"frame": False, "two_mono": True, "zero_again": False})

        record.write_text(record.read_text().replace(LATER, LATER.replace("the file of T001", "the definitions")))
        text = (self.root / "fields.toml").read_text()
        (self.root / "fields.toml").write_text(
            'imports = ["LeanCategories.Doubling.Basic", "LeanCategories.Doubling.DoubleMono", "LeanCategories.Doubling.DoublePos"]\n' + text)
        again = json.loads(self.run_in(
            sys.executable, str(PROGRAM), "specs/001-doubling/records/v1.md", "T005", "--fields", "fields.toml"))
        self.assertEqual(again["files"], files)

    def test_a_section_of_the_interface_with_a_namespace_and_a_name_that_main_has(self) -> None:
        record = self.feature / "records/v1.md"
        said = record.read_text().replace("Doubling.lean, L", "Start.lean, L").replace(
            "importing `LeanCategories.Start`.", 'The section "Doubles (T001)" of the interface.')
        record.write_text(said[: said.index("```lean")] + "```lean\nexample : start 0 = 0\n```\n\n" + said[said.index("### Accept"):])
        (self.feature / "interface.md").write_text(INTERFACE)
        (self.root / "fields.toml").write_text(
            'namespace = "LeanCategories"\nfolder = "LeanCategories/Pairs"\nimports = ["LeanCategories.Start"]\n')
        start = self.root / "LeanCategories/Start.lean"
        start.write_text(start.read_text().replace("def start", "namespace LeanCategories\n\ndef start") + "example (n : Nat) : 0 = 0 := rfl\n\nend LeanCategories\n")
        self.run_in("git", "-c", "user.name=test", "-c", "user.email=test@example.invalid", "commit", "-qam", "change")
        made = self.cut("--fields", "fields.toml", "--write")
        self.assertEqual(made["units"], {"T002": "Pair.sum_mk", "T003": "Pair.sum_start"})
        self.assertEqual(made["definitions"], ["Pair", "Pair.sum"])
        self.assertIn("with another text", made["left out"]["start"])
        self.assertEqual(made["left out"]["Pair.started"], "It uses `start`, which is left out.")
        unit = (self.feature / "records/units/T003.md").read_text()
        self.assertIn("theorem Pair.sum_start (a : Nat) : ", unit)
        self.assertIn("public import LeanCategories.Pairs.PairSumMk\n", unit)
        self.assertIn("Paths: LeanCategories/Start.lean, LeanCategories/All.lean, LeanCategories/Pairs.lean\n", record.read_text())
        self.assertIn("goes into `LeanCategories/Pairs.lean`, which imports the files of the units", record.read_text())
        self.assertIn("`LeanCategories/Pairs.lean`\n", (self.feature / "tasks.md").read_text().split("### Unit 3")[1])


if __name__ == "__main__":
    unittest.main()
