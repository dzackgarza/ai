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
theorem double_mono {a b : Nat} (h : a ≤ b) : double a ≤ double b
theorem double_pos {a : Nat} (h : 0 < a) : 0 < double a
theorem half_double (n : Nat) : half (double n) = n
theorem start_again (n : Nat) : start n = n
def pick (n : Nat) : Fin (n + 2)
theorem pick_small (n : Nat) : (pick n).val < n + 2
```

`double_pos` follows from `double_mono`.

### Accept
`just test-file LeanCategories/Doubling.lean` exits 0.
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
        env = {**os.environ, "GIT_CONFIG_GLOBAL": os.devnull}  # the commit hooks of this machine are not under test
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
        self.assertEqual(set(why), {"half_double", "start_again", "pick", "pick_small"})
        self.assertIn("Lean does not accept", why["half_double"])
        self.assertIn("on main already, as `start_eq`", why["start_again"])
        self.assertIn("more than one", why["pick"])
        self.assertIn("uses `pick`", why["pick_small"])

        # The agents' files are not there, and the definitions are.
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
        (self.root / "fields.toml").write_text('[body]\npick = "0"\n')
        made = self.cut("--fields", "fields.toml")
        self.assertIn("pick", made["definitions"])
        self.assertIn("pick_small", made["units"].values())
        self.assertEqual(self.run_in("git", "status", "--short", "-uall"), "?? fields.toml\n")


if __name__ == "__main__":
    unittest.main()
