import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

import clerk_fixture

ALIGNED = {
    "verdict": "aligned",
    "requirements": [
        {"requirement": "a.txt says new", "source": "tasks.md T001", "status": "met", "path": "a.txt", "line": 1}
    ],
    "findings": [],
}


class ReviewRegisterTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temporary = tempfile.TemporaryDirectory(prefix="review-register-")
        cls.addClassCleanup(cls.temporary.cleanup)
        home = Path(cls.temporary.name)
        cls.home = home
        cls.work = home / "project"
        cls.work.mkdir()
        cls.seed = home / "seed"
        clerk_fixture.establish(cls.seed)
        bare = cls.seed / "github/dzackgarza/project"
        subprocess.run(["git", "init", "-q", "--bare", bare], check=True)
        cls.git("init", "-q", "-b", "main")
        (cls.work / "a.txt").write_text("old\n")
        cls.git("add", ".")
        cls.git("commit", "-qm", "Start")
        (cls.work / "a.txt").write_text("new\n")
        cls.git("commit", "-qam", "Change\n\nSpec-Kit-Run: run-1\n")
        cls.git("push", "-q", str(bare), "main")
        cls.revision = cls.git("rev-parse", "HEAD")

    @classmethod
    def git(cls, *arguments):
        identity = ["-c", "user.name=Fixture", "-c", "user.email=fixture@example.invalid"]
        env = {**os.environ, "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null"}
        done = subprocess.run(
            ["git", *identity, *arguments], cwd=cls.work, env=env, check=True, capture_output=True, text=True
        )
        return done.stdout.strip()

    def setUp(self):
        self.place = Path(tempfile.mkdtemp(dir=self.home)) / "c"
        shutil.copytree(self.seed, self.place, ignore=shutil.ignore_patterns("S.*"))

    def subject(self, **changes):
        return {
            "phase": "contribution", "repository": "dzackgarza/project", "runs": ["run-1"],
            "unit": "dzackgarza/project#1", "revision": self.revision, "commits": None,
            "authority": ["https://github.com/dzackgarza/project/issues/1"], "policies": [], "request": None,
            "files": {}, "withheld": [], **changes,
        }

    def request(self, **changes):
        return clerk_fixture.file(self.place, "worker", "request", {"subject": self.subject(**changes), "files": {}})

    def review(self, role="reviewer", request=1, answer=ALIGNED, **fields):
        reviewer = {"model": "fixture", "started": "1", "ended": "2", "transcript": "0" * 64, "prompt": "0" * 64}
        form = {"request": request, "reviewer": reviewer, "answer": answer, **fields}
        return clerk_fixture.file(self.place, role, "review", form)

    def refused(self, done, *parts):
        self.assertNotEqual(done.returncode, 0, done.stdout)
        for part in parts:
            self.assertIn(part, done.stderr)

    def filed(self, done, number):
        self.assertEqual(done.returncode, 0, done.stderr)
        self.assertEqual(done.stdout.strip(), str(number))

    def entry(self, number, suffix=""):
        return self.place / f"register/entries/{number:06}.json{suffix}"

    def test_a_request_and_its_review_are_filed_once(self):
        self.filed(self.request(), 1)
        self.filed(self.request(), 1)
        facts = clerk_fixture.entries(self.place)[0]["facts"]
        self.assertEqual(facts["commits"], [self.revision])
        self.filed(self.review(), 2)
        self.refused(self.review(), "already has its review")
        self.assertEqual(clerk_fixture.entries(self.place)[1]["outcome"], "aligned")

    def test_each_role_files_only_its_own_form(self):
        self.filed(self.request(), 1)
        self.refused(self.review(role="worker"), "does not file this form")
        self.refused(
            clerk_fixture.file(self.place, "reviewer", "request", {"subject": self.subject(), "files": {}}),
            "does not file this form",
        )

    def test_the_clerk_reads_the_facts_itself(self):
        self.refused(self.request(revision="1" * 40), "GitHub does not have commit")
        self.refused(self.request(runs=["run-2"]), "No commit up to")
        self.refused(self.request(repository="other/project"), "")
        self.assertEqual(clerk_fixture.entries(self.place), [])

    def test_the_outcome_follows_from_the_answer(self):
        self.filed(self.request(), 1)
        missing = json.loads(json.dumps(ALIGNED))
        missing["requirements"][0]["path"] = "absent.txt"
        self.filed(self.review(answer=missing), 2)
        self.assertEqual(clerk_fixture.entries(self.place)[1]["outcome"], "adverse")

    def test_an_unfinished_review_is_short_and_leaves_the_request_open(self):
        self.filed(self.request(), 1)
        self.filed(
            clerk_fixture.file(self.place, "reviewer", "review", {"request": 1, "unfinished": "No model answered."}), 2
        )
        self.filed(self.review(), 3)

    def test_a_malformed_form_is_refused(self):
        self.refused(clerk_fixture.file(self.place, "worker", "request", "not JSON"), "")
        self.refused(self.request(extra="field"), "")
        self.filed(self.request(), 1)
        self.refused(self.review(answer={"verdict": "aligned"}), "")
        self.refused(self.review(outcome="aligned"), "A review form holds")
        self.assertEqual(len(clerk_fixture.entries(self.place)), 1)

    def test_an_entry_that_the_clerk_did_not_write_stops_the_register(self):
        self.filed(self.request(), 1)
        self.filed(self.review(answer={**ALIGNED, "verdict": "tasks_appended"}), 2)
        good = {number: (self.entry(number).read_text(), self.entry(number, ".asc").read_text()) for number in (1, 2)}
        clean = self.place / "clean"
        shutil.copytree(self.place / "register", clean)

        def restore():
            shutil.rmtree(self.place / "register")
            shutil.copytree(clean, self.place / "register")

        self.entry(2).write_text(good[2][0].replace('"adverse"', '"aligned"'))
        self.refused(self.request(unit="dzackgarza/project#2"), "000002.json")
        restore()
        self.entry(1).write_text(good[1][0].replace("project#1", "project#9"))
        self.refused(self.request(unit="dzackgarza/project#2"), "00000")
        restore()
        written = {**json.loads(good[2][0]), "number": 3, "outcome": "aligned"}
        self.entry(3).write_text(json.dumps(written))
        self.refused(self.request(unit="dzackgarza/project#2"), "000003.json")
        self.entry(3, ".asc").write_text(good[2][1])
        self.refused(self.request(unit="dzackgarza/project#2"), "000003.json")
        restore()
        self.entry(3).write_text(good[2][0])
        self.entry(3, ".asc").write_text(good[2][1])
        self.refused(self.request(unit="dzackgarza/project#2"), "00000")
        restore()
        self.entry(1).unlink()
        self.refused(self.request(unit="dzackgarza/project#2"), "00000")
        restore()
        other = self.place / "other"
        clerk_fixture.establish(other)
        subprocess.run(
            ["gpg", "--homedir", str(other / "home/.gnupg"), "--batch", "--yes", "--armor", "--output",
             str(self.entry(2, ".asc")), "--detach-sign", str(self.entry(2))],
            check=True, capture_output=True,
        )
        self.refused(self.request(unit="dzackgarza/project#2"), "000002.json")
        restore()
        self.filed(self.request(unit="dzackgarza/project#2"), 3)

    def test_an_assignment_signed_with_a_key_that_its_caller_names_is_refused(self):
        key = self.place / "home/.local/state/speckit-review/authority"
        key.parent.mkdir(parents=True)
        subprocess.run(["ssh-keygen", "-q", "-t", "ed25519", "-N", "", "-f", str(key)], check=True)
        signer = "speckit-research-review " + " ".join(key.with_suffix(".pub").read_text().split()[:2])
        subprocess.run(["git", "remote", "add", "origin", "https://github.com/dzackgarza/project"], cwd=self.work)
        assigned = ["task", "specs/001:T001", "specs/001", "software", "a comment of the owner"]
        role, unit, feature, domain, authority = assigned
        env = {**os.environ, "HOME": str(self.place / "home"), "CLERK_FIXTURE": str(self.place)}
        env |= {
            "REVIEW_ROLE": role, "REVIEW_WORK_UNIT": unit, "REVIEW_FEATURE": feature, "REVIEW_DOMAIN": domain,
            "REVIEW_AUTHORITY": authority, "REVIEW_TASKS": "T001", "REVIEW_PLAN": self.revision,
            "REVIEW_SIGNERS": signer,
        }

        def review(*arguments):
            return subprocess.run(
                [clerk_fixture.BINARY, "review", *arguments], cwd=self.work, env=env, capture_output=True, text=True
            )

        token = review("authorize", "dzackgarza/project", *assigned, "T001", self.revision)
        self.assertEqual(token.returncode, 0, token.stderr)
        env["REVIEW_ALLOCATION"] = token.stdout.strip()
        refused = review("check-plan")
        self.assertNotEqual(refused.returncode, 0)
        self.assertIn("ssh-keygen -Y verify", refused.stderr)
        (self.place / "signers").write_text(signer + "\n")
        self.assertIn("specs/001/spec.md", review("check-plan").stderr)



if __name__ == "__main__":
    unittest.main()
