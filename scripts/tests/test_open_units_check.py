"""open_units_check.py on a small repository, with real Git and just."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

PROGRAM = Path(__file__).resolve().parents[1] / "open_units_check.py"

TASK = """### Unit {n}: {task}

Paths: `{path}`

- [ ] {task} id = "{task}"
      prerequisites = {needs}
      Agent: open-high.

"""

RECORD = """# {task}: State a fact

## Write

Create `{path}` with exactly this text. Replace each comment `-- to prove` by a proof.

```lean
/-- A fact. -/
theorem fact{n} (a : Nat) :
    a = a := by
  -- to prove

end
```

## Check

Run at the root of the repository:

```sh
grep -q fact{n} {path}
```
"""

PROVED = "/-- A fact. -/\ntheorem fact{n} (a : Nat) :\n    a = a := by\n  {proof}\n\nend\n"


class OpenUnitsCheckTest(unittest.TestCase):
    def setUp(self) -> None:
        held = tempfile.TemporaryDirectory()
        self.addCleanup(held.cleanup)
        self.root = Path(held.name)
        self.git("init", "-q", "-b", "main")
        self.git("config", "user.name", "test")
        self.git("config", "user.email", "test@example.invalid")
        feature = self.root / "specs/005-facts"
        (feature / "records/units").mkdir(parents=True)
        needs = {1: [], 2: ["T1"], 3: []}
        (feature / "tasks.md").write_text("https://github.com/o/r/issues/30\n\n" + "".join(
            TASK.format(n=n, task=f"T{n}", path=f"Fact{n}.lean", needs=json.dumps(needs[n])) for n in needs))
        for n in needs:
            (feature / f"records/units/T{n}.md").write_text(RECORD.format(n=n, task=f"T{n}", path=f"Fact{n}.lean"))
        (self.root / "justfile").write_text(
            "test-commit:\n    git diff --cached --quiet && exit 1 || true\n\ntest:\n    ! grep -rn breaks --include=*.lean .\n")
        self.git("add", ".")
        self.git("commit", "-qm", "plan")

    def git(self, *args: str) -> str:
        return subprocess.run(["git", *args], cwd=self.root, check=True, capture_output=True, text=True).stdout.strip()

    def unit(self, n: int, text: str | None = None, **others: str) -> str:
        """The branch of unit n with the given text, as a fetch would leave it."""
        self.git("switch", "-q", "--detach", "main")
        files = {f"Fact{n}.lean": PROVED.format(n=n, proof="rfl") if text is None else text, **others}
        for path, content in files.items():
            (self.root / path).write_text(content)
        self.git("add", ".")
        self.git("commit", "-qm", f"T{n}")
        sha = self.git("rev-parse", "HEAD")
        self.git("update-ref", f"refs/remotes/origin/unit/005/T{n}", sha)
        self.git("switch", "-q", "main")
        return sha

    def program(self, *args: str) -> dict:
        got = subprocess.run([sys.executable, str(PROGRAM), *args], cwd=self.root, check=False, capture_output=True, text=True)
        self.assertEqual(got.returncode, 0, got.stderr)
        return json.loads(got.stdout)

    def land(self, reviews: dict, *tasks: str) -> dict:
        path = self.root / ".git/reviews.json"
        path.write_text(json.dumps(reviews))
        return self.program("land", "--reviews", str(path), "--gate", "just test", *tasks)

    def refused(self, text: str, reason: str, **others: str) -> None:
        self.unit(1, text, **others)
        result = self.program("check", "005/T1")["005/T1"]
        self.assertEqual(result["status"], "failed", result)
        self.assertIn(reason, result["output"])
        self.assertEqual(self.git("status", "--porcelain"), "")

    def test_check_accepts_a_proof_a_term_and_a_private_theorem(self) -> None:
        proved = PROVED.format(n=1, proof="rfl")
        for text in (
            proved,
            proved.replace(":= by\n  rfl", ":= rfl"),
            proved.replace("/-- A fact", "/-- Help. -/\nprivate theorem help : True := trivial\n\n/-- A fact"),
        ):
            self.unit(1, text)
            self.assertEqual(self.program("check", "005/T1")["005/T1"]["status"], "passed", text)
            self.git("reset", "-q", "--hard", "HEAD~1")

    def test_check_refuses_what_differs_from_the_record(self) -> None:
        proved = PROVED.format(n=1, proof="rfl")
        self.refused(proved.replace("a = a :=", "a = a ∨ True :="), "not in the record")
        self.refused(proved.replace("(a : Nat)", "(a : Nat) (h : False)"), "missing or changed")
        self.refused(proved.replace("/-- A fact", "instance : Zero Nat := ⟨1⟩\n\n/-- A fact"), "not in the record")
        self.refused(proved + "\ntheorem more : True := trivial\n", "after the end")

    def test_check_refuses_an_unproved_unit_another_file_and_a_failing_command(self) -> None:
        self.refused(PROVED.format(n=1, proof="sorry"), "avoids the kernel")
        self.refused(PROVED.format(n=1, proof="run_tac pure ()"), "runs a program")
        self.refused(PROVED.format(n=1, proof="rfl"), "not under `Paths:`", justfile="test:\n    true\n")
        record = self.root / "specs/005-facts/records/units/T1.md"
        record.write_text(record.read_text().replace("grep -q fact1", "grep -q nothing"))
        self.git("commit", "-qam", "another check")
        self.refused(PROVED.format(n=1, proof="rfl"), "exit status 1")

    def test_check_builds_a_unit_on_its_prerequisite(self) -> None:
        self.unit(1), self.unit(2)
        self.assertEqual(self.program("check", "005/T2")["005/T2"]["status"], "waits")
        both = self.program("check", "005/T2", "005/T1")
        self.assertEqual({t: r["status"] for t, r in both.items()}, {"005/T1": "passed", "005/T2": "passed"})

    def test_land_commits_each_reviewed_unit_and_leaves_out_the_one_that_breaks_the_gate(self) -> None:
        review = {"writers": ["A"], "reviewers": ["B"]}
        reviews = {
            "005/T1": {**review, "sha": self.unit(1)},
            "005/T2": {**review, "sha": self.unit(2)},
            "005/T3": {**review, "sha": self.unit(3, PROVED.format(n=3, proof="rfl -- breaks"))},
        }
        landed = self.land(reviews, "005/T3", "005/T2", "005/T1")
        self.assertEqual({t: r["status"] for t, r in landed.items()},
                         {"005/T1": "passed", "005/T2": "passed", "005/T3": "failed"})
        self.assertEqual(self.git("log", "--format=%s", "-3").split("\n"),
                         ["State a fact (#30)", "State a fact (#30)", "plan"])
        self.assertIn("- [x] T2 ", (self.root / "specs/005-facts/tasks.md").read_text())
        self.assertIn("- [ ] T3 ", (self.root / "specs/005-facts/tasks.md").read_text())
        self.assertIn("Written by A, reviewed by B.", self.git("log", "-1", "--format=%B"))

    def test_land_refuses_a_missing_own_or_outdated_review(self) -> None:
        sha = self.unit(1)
        for review in (
            {}, {"writers": ["A"], "reviewers": ["A"], "sha": sha}, {"writers": ["A"], "reviewers": ["B"], "sha": "0" * 40},
            {"writers": ["A", "B"], "reviewers": ["B"], "sha": sha}, {"writers": [], "reviewers": ["B"], "sha": sha},
        ):
            result = self.land({"005/T1": review}, "005/T1")["005/T1"]
            self.assertEqual(result["status"], "failed", review)
        self.assertEqual(self.git("rev-list", "--count", "HEAD"), "1")

    def test_confirm_refuses_a_commit_that_is_not_the_reviewed_change(self) -> None:
        base, sha = self.git("rev-parse", "main"), self.unit(1)
        reviews = {"005/T1": {"writers": ["A"], "reviewers": ["B"], "sha": sha}}
        remote = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.git("clone", "-q", "--bare", "file://" + str(self.root), str(remote / "o/r.git"))
        self.git("push", "-q", str(remote / "o/r.git"), "refs/remotes/origin/unit/005/T1:refs/heads/unit/005/T1")
        self.land(reviews, "005/T1")
        landed = self.git("rev-parse", "HEAD")
        path = self.root / ".git/reviews.json"
        env = {**os.environ, "PUSH_TOKEN": "none", "GITHUB_REPOSITORY": "o/r", "GIT_CONFIG_COUNT": "1",
               "GIT_CONFIG_KEY_0": f"url.file://{remote}/.insteadOf",
               "GIT_CONFIG_VALUE_0": "https://x-access-token:none@github.com/"}

        def confirmed() -> str:
            clone = tempfile.mkdtemp(dir=remote)
            got = subprocess.run(["bash", str(PROGRAM.with_name("units-confirm.sh")), str(self.root), base, str(path), clone],
                                 check=False, capture_output=True, text=True, env=env)
            return "" if got.returncode == 0 else got.stderr or "no reason"

        self.assertEqual(confirmed(), "")

        def forged(file: str, old: str, new: str) -> None:
            self.git("reset", "-q", "--hard", landed)
            held = self.root / file
            held.write_text(held.read_text().replace(old, new))
            self.git("commit", "-qa", "--amend", "--no-edit")

        forged("Fact1.lean", "rfl", "sorry")
        self.assertIn("changes other lines", confirmed())
        forged("justfile", "true", "false")
        self.assertIn("changes other lines", confirmed())
        forged("specs/005-facts/tasks.md", "- [ ] T3", "- [x] T3")
        self.assertIn("changes more in", confirmed())
        self.git("reset", "-q", "--hard", landed)
        self.git("commit", "-q", "--allow-empty", "-m", "Something else")
        self.assertIn("belongs to no reviewed unit", confirmed())


if __name__ == "__main__":
    unittest.main()
