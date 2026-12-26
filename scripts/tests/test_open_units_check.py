"""open_units_check.py on a small repository, with real Git and just."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from open_units_check import last_json, read_units, unchecked_line

os.environ["GIT_CONFIG_GLOBAL"] = os.devnull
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
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")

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

    def review(self, task: str, sha: str, writers: list[str], *answers: tuple[str, str], line: str = "/-- A fact. -/") -> None:
        """Put the answers of the reviewers of a commit on the branch of records."""
        events = [{"what": "answer of the writer", "writers": writers}] + [
            {"what": "answer of the reviewer", "sha": sha, "model": model,
             "text": f"I read it.\n\n```json\n{json.dumps({task: {'verdict': verdict, 'findings': ['line 1'], 'read': [{'line': line, 'means': 'the proof'}]}})}\n```"}
            for model, verdict in answers]
        env = {**os.environ, "GIT_INDEX_FILE": str(self.root / ".git/records")}
        blob = subprocess.run(["git", "hash-object", "-w", "--stdin"], cwd=self.root, check=True, capture_output=True, text=True,
                              input="".join(json.dumps(e) + "\n" for e in events)).stdout.strip()
        subprocess.run(["git", "update-index", "--add", "--cacheinfo", f"100644,{blob},{task}.jsonl"], cwd=self.root, check=True, env=env)
        tree = subprocess.run(["git", "write-tree"], cwd=self.root, check=True, env=env, capture_output=True, text=True).stdout.strip()
        self.git("update-ref", "refs/remotes/origin/unit-records", self.git("commit-tree", tree, "-m", "Records"))

    def land(self, *tasks: str) -> dict:
        return self.program("land", "--gate", "just test", *tasks)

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

    def test_check_accepts_a_file_name_with_a_letter_outside_ascii(self) -> None:
        for path in ("tasks.md", "records/units/T1.md"):
            text = self.root / "specs/005-facts" / path
            text.write_text(text.read_text().replace("Fact1.lean", "Fact₁.lean"))
        self.git("commit", "-qam", "another name")
        self.git("switch", "-q", "--detach", "main")
        (self.root / "Fact₁.lean").write_text(PROVED.format(n=1, proof="rfl"))
        self.git("add", ".")
        self.git("commit", "-qm", "T1")
        self.git("update-ref", "refs/remotes/origin/unit/005/T1", "HEAD")
        self.git("switch", "-q", "main")
        got = self.program("check", "005/T1")["005/T1"]
        self.assertEqual(got["status"], "passed", got)

    def test_a_table_of_a_review_unit_passes_by_the_command_of_its_record(self) -> None:
        feature = self.root / "specs/005-facts"
        text = (feature / "tasks.md").read_text()
        (feature / "tasks.md").write_text(text.replace("Fact1.lean", "found.tsv").replace("Agent: open-high", "Role: review. Agent: open-high", 1))
        (feature / "records/units/T1.md").write_text(
            "# T1: Review the facts\n\n## Write\n\nWrite `found.tsv`, one row for each fact.\n\n## Check\n\n```sh\ngrep -q fact found.tsv\n```\n")
        self.git("commit", "-qam", "a review")
        for row, status in (("fact1\tnone\n", "passed"), ("nothing\n", "failed")):
            self.git("switch", "-q", "--detach", "main")
            (self.root / "found.tsv").write_text(row)
            self.git("add", ".")
            self.git("commit", "-qm", "T1")
            self.git("update-ref", "refs/remotes/origin/unit/005/T1", "HEAD")
            self.git("switch", "-q", "main")
            self.assertEqual(self.program("check", "005/T1")["005/T1"]["status"], status)
            self.git("reset", "-q", "--hard", "HEAD~1" if status == "passed" else "HEAD")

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

    def test_a_program_unit_uses_what_its_record_names(self) -> None:
        change = "# T1\n\n## Change\n\n1. `clock` returns the time with `IO.ofExcept`.\n\n## Check\n\nNo `sorry`, no `run_cmd`.\n"
        patch = "+++ b/Reap.lean\n+  IO.ofExcept (stamp out.stdout)\n"
        self.assertIsNone(unchecked_line(patch, change))
        self.assertEqual(unchecked_line(patch, RECORD), "  IO.ofExcept (stamp out.stdout)")
        self.assertEqual(unchecked_line(patch + "+run_cmd IO.println 1\n", change), "run_cmd IO.println 1")

    def test_a_forgotten_bracket_loses_no_verdict(self) -> None:
        whole = {f"005/T{n}": {"verdict": v, "findings": [], "read": [{"line": "a [b", "means": "say \"c}\""}]}
                 for n, v in ((705, "accept"), (706, "reject"), (716, "accept"))}
        text = json.dumps(whole)
        for block in (text, text[:-1], text[:-2], text.replace("}]}, ", "}], ")):
            self.assertEqual(last_json(f"Read.\n```json\n{block}\n```\n"), whole)
        self.assertNotIn("005/T716", last_json(f"```json\n{text[:-30]}\n```"))
        lean = "The line is now:\n\n```lean\n  rfl\n```\n\nThe commands exit 0.\n\n"
        self.assertEqual(last_json(f"{lean}```json\n{text}\n```"), whole)
        self.assertEqual(last_json(lean), {})

    def test_a_bare_writer_reply_preserves_its_unit_result(self) -> None:
        reply = '{"013/T039": {"status": "complete", "report": ""}}\n'
        self.assertEqual(last_json(reply), {"013/T039": {"status": "complete", "report": ""}})

    def test_qualified_prerequisite_waits_only_until_its_own_task_is_done(self) -> None:
        producer = self.root / "specs/005-facts/tasks.md"
        consumer = self.root / "specs/007-geometry"
        (consumer / "records/units").mkdir(parents=True)
        needs = ["o/r#30:T1", "o/r#30:T3", "other/r#30:T1", "o/r#99:T1"]
        (consumer / "tasks.md").write_text("https://github.com/o/r/issues/39\n\n" +
            TASK.format(n=4, task="T4", path="Fact4.lean", needs=json.dumps(needs)))
        (consumer / "records/units/T4.md").write_text(RECORD.format(n=4, task="T4", path="Fact4.lean"))
        self.assertEqual(read_units(self.root)["007/T4"].prerequisites, tuple(needs))
        producer.write_text(producer.read_text().replace("- [ ] T1 ", "- [x] T1 "))
        self.assertEqual(read_units(self.root)["007/T4"].prerequisites, tuple(needs[1:]))

    def test_check_builds_a_unit_on_its_prerequisite(self) -> None:
        self.unit(1), self.unit(2)
        self.assertEqual(self.program("check", "005/T2")["005/T2"]["status"], "waits")
        both = self.program("check", "005/T2", "005/T1")
        self.assertEqual({t: r["status"] for t, r in both.items()}, {"005/T1": "passed", "005/T2": "passed"})

    def test_land_commits_each_reviewed_unit_and_leaves_out_the_one_that_breaks_the_gate(self) -> None:
        for n, proof in {1: "rfl", 2: "rfl", 3: "rfl -- breaks"}.items():
            self.review(f"005/T{n}", self.unit(n, PROVED.format(n=n, proof=proof)), ["A"], ("B", "accept"))
        landed = self.land("005/T3", "005/T2", "005/T1")
        self.assertEqual({t: r["status"] for t, r in landed.items()},
                         {"005/T1": "passed", "005/T2": "passed", "005/T3": "failed"})
        self.assertEqual(self.git("log", "--format=%s", "-3").split("\n"),
                         ["State a fact (#30)", "State a fact (#30)", "plan"])
        self.assertIn("- [x] T2 ", (self.root / "specs/005-facts/tasks.md").read_text())
        self.assertIn("- [ ] T3 ", (self.root / "specs/005-facts/tasks.md").read_text())
        self.assertIn("Written by A, reviewed by B.", self.git("log", "-1", "--format=%B"))

    def test_land_writes_a_generated_file_again_when_main_changed_it_meanwhile(self) -> None:
        feature = self.root / "specs/005-facts"
        (self.root / ".gitattributes").write_text("/names linguist-generated merge=generated\n")
        (self.root / "names").write_text("")
        (self.root / "justfile").write_text(
            "test-commit:\n    git ls-files 'Fact*.lean' | diff - <(git show :names)\n\ntest:\n    true\n\n"
            "generate:\n    ls Fact*.lean > names\n\nset shell := ['bash', '-c']\n")
        tasks = feature / "tasks.md"
        tasks.write_text(tasks.read_text().replace(".lean`", ".lean`, `names`"))
        for record in (feature / "records/units").iterdir():
            record.write_text(record.read_text().replace("```sh\n", "```sh\njust generate\n"))
        self.git("add", ".")
        self.git("commit", "-qm", "a generated file")
        self.git("update-ref", "refs/remotes/origin/main", "HEAD")
        for n in (1, 3):
            self.review(f"005/T{n}", self.unit(n, names=f"Fact{n}.lean\n"), ["A"], ("B", "accept"))
        (self.root / "Fact0.lean").write_text("/-- Another change of main. -/\n")
        (self.root / "names").write_text("Fact0.lean\n")
        self.git("add", ".")
        self.git("commit", "-qm", "main moves")
        for n in (1, 3):
            landed = self.land(f"005/T{n}")[f"005/T{n}"]
            self.assertEqual(landed["status"], "passed", landed)
        self.assertEqual(self.git("show", "HEAD:names"), "Fact0.lean\nFact1.lean\nFact3.lean")

    def test_land_refuses_a_missing_own_or_outdated_review(self) -> None:
        sha = self.unit(1)
        self.assertIn("no review", self.land("005/T1")["005/T1"]["output"])
        for commit, writers, answers, why in (
            (sha, ["A"], [("A", "accept")], "no review"),
            ("0" * 40, ["A"], [("B", "accept")], "no review"),
            (sha, ["A", "B"], [("B", "accept")], "no review"),
            (sha, [], [("B", "accept")], "no review"),
            (sha, ["A", "an unrecorded agent"], [("B", "accept"), ("B", "accept")], "no review"),
            (sha, ["A"], [("C", "reject"), ("B", "accept")], "C refused"),
        ):
            self.review("005/T1", commit, writers, *answers)
            result = self.land("005/T1")["005/T1"]
            self.assertEqual(result["status"], "failed", answers)
            self.assertIn(why, result["output"])
        self.review("005/T1", sha, ["A"], ("B", "accept"), line="nothing of the change")
        self.assertIn("no review", self.land("005/T1")["005/T1"]["output"])
        self.assertEqual(self.git("rev-list", "--count", "HEAD"), "1")

    def test_confirm_refuses_a_commit_that_is_not_the_reviewed_change(self) -> None:
        base, sha = self.git("rev-parse", "main"), self.unit(1)
        self.review("005/T1", sha, ["A"], ("B", "accept"))
        remote = Path(self.enterContext(tempfile.TemporaryDirectory()))
        self.git("clone", "-q", "--bare", "file://" + str(self.root), str(remote / "o/r.git"))
        self.git("push", "-q", str(remote / "o/r.git"), "refs/remotes/origin/unit/005/T1:refs/heads/unit/005/T1",
                 "refs/remotes/origin/unit-records:refs/heads/unit-records")
        self.land("005/T1")
        landed = self.git("rev-parse", "HEAD")
        env = {**os.environ, "PUSH_TOKEN": "none", "GITHUB_REPOSITORY": "o/r", "GIT_CONFIG_COUNT": "1",
               "GIT_CONFIG_KEY_0": f"url.file://{remote}/.insteadOf",
               "GIT_CONFIG_VALUE_0": "https://x-access-token:none@github.com/"}

        def confirmed() -> str:
            clone = tempfile.mkdtemp(dir=remote)
            got = subprocess.run(["bash", str(PROGRAM.with_name("units-confirm.sh")), str(self.root), base, clone],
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
