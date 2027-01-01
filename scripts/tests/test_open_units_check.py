"""open_units_check.py on a small repository, with real Git and just."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from open_units_check import answer_object, read_units, unchecked_line

os.environ["GIT_CONFIG_GLOBAL"] = os.devnull
PROGRAM = Path(__file__).resolve().parents[1] / "open_units_check.py"

def facts(numbers=None, feature="005-facts", issue="o/r#30"):
    numbers = numbers or {1: [], 2: ["T1"], 3: []}
    tasks, units = [], []
    for n, prerequisites in numbers.items():
        path, task = f"Fact{n}.lean", f"T{n}"
        units.append(dict(id=str(n), milestone_id="v1.1", task_ids=[task], paths=[path],
                          agent_class="open-high", budget_hours=1))
        template = dict(path=path, content=PROVED.format(n=n, proof="-- to prove"), gap="-- to prove")
        brief = dict(kind="proof", title="State a fact", statement=f"Prove fact{n}.",
                     templates=[template], hints=[], sources=[])
        tasks.append(dict(id=task, description=f"Prove fact{n}", prerequisites=prerequisites,
                          requirements=["R1"], acceptance="The proof compiles", expected_evidence=path,
                          checks=[[dict(command=f"grep -q fact{n} {path}", expected=[])]], brief=brief))
    search = dict(tasks=[t["id"] for t in tasks], searched_on="2026-12-20", sources=[], queries=[],
                  result="internal", matches=[], note="Each statement uses reflexivity.")
    return dict(schema_version="speckit.plan.v1", feature=feature, issue=issue, title="Facts",
                workflow="research-task", tasks=tasks, units=units,
                requirements=[dict(id="R1", statement="State each fact", acceptance="The proofs compile")],
                milestones=[dict(id="v1.1", title="Facts", deliverable="Proofs", inspect="git log",
                                 acceptance_cmd="just test", budget_hours=4)],
                formalization_search=dict(sources=[], records=[search]))


def receipt(task):
    return (f"Deliver {task}\n\nSpec-Kit-Feature: specs/005-facts\nSpec-Kit-Unit: {task[1:]}\n"
            f"Spec-Kit-Tasks: {task}\nSpec-Kit-Run: fixture\nSpec-Kit-Step: git-commit-execute")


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
        feature.mkdir(parents=True)
        self.plan = feature / "plan.json"
        self.plan.write_text(json.dumps(facts()))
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
             "text": json.dumps({task: {"verdict": verdict, "findings": ["line 1"],
                                         "read": [{"line": line, "means": "the proof"}]}})}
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
        self.plan.write_text(self.plan.read_text().replace("Fact1.lean", "Fact₁.lean"))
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
        data = facts()
        data["units"][0]["paths"] = ["found.tsv"]
        data["tasks"][0].update(
            checks=[[dict(command="grep -q fact found.tsv", expected=[])]],
            brief=dict(kind="review", title="Review the facts", statement="Write one row for each fact.",
                       templates=[], sources=[], hints=[]))
        self.plan.write_text(json.dumps(data))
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
        self.refused(PROVED.format(n=1, proof="rfl"), "undeclared files", justfile="test:\n    true\n")
        self.plan.write_text(self.plan.read_text().replace("grep -q fact1", "grep -q nothing"))
        self.git("commit", "-qam", "another check")
        self.refused(PROVED.format(n=1, proof="rfl"), "exit status 1")

    def test_a_program_unit_uses_what_its_record_names(self) -> None:
        change = {"Reap.lean": "  IO.ofExcept (stamp out.stdout)"}
        patch = "+++ b/Reap.lean\n+  IO.ofExcept (stamp out.stdout)\n"
        self.assertIsNone(unchecked_line(patch, change))
        self.assertEqual(unchecked_line(patch, {}), "  IO.ofExcept (stamp out.stdout)")
        self.assertEqual(unchecked_line(patch + "+run_cmd IO.println 1\n", change), "run_cmd IO.println 1")

    def test_only_a_complete_structured_reply_supplies_verdicts(self) -> None:
        whole = {"005/T1": {"verdict": "accept", "findings": [], "read": [{"line": "a [b", "means": "proof"}]}}
        text = json.dumps(whole)
        self.assertEqual(answer_object(text), whole)
        for malformed in (text[:-1], "Read.\n" + text, "[" + text + "]"):
            self.assertEqual(answer_object(malformed), {})

    def test_a_bare_writer_reply_preserves_its_unit_result(self) -> None:
        reply = '{"013/T039": {"status": "complete", "report": ""}}\n'
        self.assertEqual(answer_object(reply), {"013/T039": {"status": "complete", "report": ""}})

    def test_qualified_prerequisite_waits_only_until_its_own_task_is_done(self) -> None:
        consumer = self.root / "specs/007-geometry"
        consumer.mkdir()
        refs = [("o/r#30", "T1"), ("o/r#30", "T3"), ("other/r#30", "T1"), ("o/r#99", "T1")]
        needs = tuple(f"{issue}:{task}" for issue, task in refs)
        plan = facts({4: [dict(issue=issue, task=task) for issue, task in refs]}, consumer.name, "o/r#39")
        (consumer / "plan.json").write_text(json.dumps(plan))
        self.git("add", str(consumer))
        self.git("commit", "-qm", "Plan the consumer")
        self.assertEqual(read_units(self.root)["007/T4"].prerequisites, needs)
        self.git("commit", "--allow-empty", "-qm", receipt("T1"))
        self.assertEqual(read_units(self.root)["007/T4"].prerequisites, needs[1:])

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
        units = read_units(self.root)
        self.assertEqual(units["005/T2"].commit, self.git("rev-parse", "HEAD"))
        self.assertFalse(units["005/T3"].done)
        self.assertIn("Written by A, reviewed by B.", self.git("log", "-1", "--format=%B"))

    def test_land_writes_a_generated_file_again_when_main_changed_it_meanwhile(self) -> None:
        (self.root / ".gitattributes").write_text("/names linguist-generated merge=generated\n")
        (self.root / "names").write_text("")
        (self.root / "justfile").write_text(
            "test-commit:\n    git ls-files 'Fact*.lean' | diff - <(git show :names)\n\ntest:\n    true\n\n"
            "generate:\n    ls Fact*.lean > names\n\nset shell := ['bash', '-c']\n")
        data = facts()
        for unit, task in zip(data["units"], data["tasks"]):
            unit["paths"].append("names")
            task["checks"][0].insert(0, dict(command="just generate", expected=[]))
        self.plan.write_text(json.dumps(data))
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
        forged("specs/005-facts/plan.json", "Prove fact3.", "Change fact3.")
        self.assertIn("changes other lines", confirmed())
        self.git("reset", "-q", "--hard", landed)
        self.git("commit", "-q", "--allow-empty", "-m", "Something else")
        self.assertIn("belongs to no unique planned unit", confirmed())


if __name__ == "__main__":
    unittest.main()
