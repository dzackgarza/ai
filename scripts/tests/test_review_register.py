import base64
import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

import clerk_fixture

ACCEPTANCE = "https://github.com/dzackgarza/project/issues/1#issuecomment-1"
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
        subprocess.run(["git", "init", "-q", "--bare", "--initial-branch=main", bare], check=True)
        cls.git("init", "-q", "-b", "main")
        (cls.work / "a.txt").write_text("old\n")
        (cls.work / "specs/001").mkdir(parents=True)
        for name in ("spec.md", "plan.md"):
            (cls.work / "specs/001" / name).write_text("Accepted.\n")
        (cls.work / "specs/001/tasks.md").write_text("- [x] T001 Done\n- [ ] T002 Change a.txt\n")
        cls.git("add", ".")
        cls.git("commit", "-qm", "Start")
        (cls.work / "a.txt").write_text("new\n")
        cls.git("commit", "-qam", "Change\n\nSpec-Kit-Run: run-1\n")
        cls.git("push", "-q", str(bare), "main")
        cls.revision = cls.git("rev-parse", "HEAD")
        cls.git("switch", "-qc", "credited")
        cls.git("commit", "--allow-empty", "-qm",
                "Work\n\nSpec-Kit-Run: run-9\nCo-Authored-By: Kimi K3.1 Pro <agent@example.invalid>")
        cls.credited = cls.git("rev-parse", "HEAD")
        cls.git("push", "-q", str(bare), "credited")
        cls.git("switch", "-q", "main")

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

    def document(self, phase, text, **changes):
        files = {"a.txt": hashlib.sha256(text.encode()).hexdigest()}
        subject = self.subject(phase=phase, revision=None, files=files, **changes)
        return clerk_fixture.file(self.place, "worker", "request", {"subject": subject, "files": {"a.txt": text}})

    def earlier(self, number):
        return clerk_fixture.entries(self.place)[number - 1]["earlier"]

    def review(self, role="reviewer", request=1, answer=ALIGNED, model="fixture/one", **fields):
        hour = {"fixture/one": 1, "fixture/two": 3}.get(model, 5)
        reviewer = {"model": model, "started": str(hour), "ended": str(hour + 1), "transcript": "0" * 64, "prompt": "0" * 64}
        reviewer |= fields.pop("hours", {})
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

    def test_laptop_uses_one_remote_clerk_and_checks_its_signature(self):
        ssh = self.place / "ssh"
        ssh.write_text("""#!/usr/bin/env python3
import os, pathlib, sys
place = pathlib.Path(os.environ["CLERK_FIXTURE"])
assert sys.argv[1:6] == ["-o", "BatchMode=yes", "-o", "ConnectTimeout=10", "rack"]
command = sys.argv[6:]
if command == ["sh", "-s"]:
    checks = sys.stdin.read()
    assert "sudo -n -l -u clerk /usr/local/bin/clerk request" in checks
    assert "systemctl is-active --quiet review-queue.service" in checks
elif command == ["python3", "-"]:
    source = sys.stdin.read().replace("/var/lib/clerk/entries", str(place / "register/entries"))
    os.execl(sys.executable, sys.executable, "-c", source)
elif command == ["sudo", "-n", "-u", "clerk", "/usr/local/bin/clerk", "request"]:
    binary = os.environ["TEST_FLOW"]
    os.execl(binary, binary, "fixture", "counter", "request")
else:
    sys.exit(str(command))
""")
        ssh.chmod(0o755)
        clerk_fixture.answer(self.place, answer=ALIGNED)
        env = dict(os.environ, PATH=f"{self.place}:{os.environ['PATH']}",
                   CLERK_FIXTURE=str(self.place), TEST_FLOW=str(clerk_fixture.BINARY))

        def client():
            return subprocess.run(
                [clerk_fixture.BINARY, "laptop"], env=env, capture_output=True, text=True,
                input=json.dumps({"subject": self.subject(), "files": {}}), timeout=15,
            )

        result = client()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual([e["form"] for e in clerk_fixture.entries(self.place)], ["request", "review", "review"])
        self.entry(3, ".asc").write_text("invalid")
        self.refused(client(), "signature")
        ssh.write_text("#!/bin/sh\nexit 255\n")
        self.refused(client(), "status 255")

    def test_a_request_is_filed_once_and_takes_one_review_from_each_of_two_models(self):
        self.filed(self.request(), 1)
        self.filed(self.request(), 1)
        facts = clerk_fixture.entries(self.place)[0]["facts"]
        self.assertEqual(facts["commits"], [self.revision])
        self.filed(self.review(), 2)
        self.refused(self.review(), "already reviewed request 1")
        self.refused(self.review(model="fixture/two", hours={"started": "1", "ended": "3"}), "Reviews follow one another")
        self.filed(self.review(model="fixture/two"), 3)
        self.refused(self.review(model="fixture/three"), "already has its reviews")
        self.assertEqual(clerk_fixture.entries(self.place)[1]["outcome"], "aligned")

    def test_each_role_files_only_its_own_form(self):
        self.filed(self.request(), 1)
        self.refused(self.review(role="worker"), "does not file this form")
        self.refused(
            clerk_fixture.file(self.place, "reviewer", "request", {"subject": self.subject(), "files": {}}),
            "does not file this form",
        )

    def test_the_clerk_reads_the_facts_itself(self):
        self.refused(self.request(revision="1" * 40), "GitHub does not have 1111")
        self.refused(self.request(runs=["run-2"]), "No commit up to")
        self.refused(self.request(repository="other/project"), "")
        self.assertEqual(clerk_fixture.entries(self.place), [])

    def supervise(self, kind, answer, run="drive-1", place="gate", role="worker", **fields):
        form = {"run": run, "place": place, "kind": f"supervision-{kind}", "answer": answer, **fields}
        return clerk_fixture.file(self.place, role, "supervise", form)

    def test_a_supervisor_states_what_it_saw_and_the_clerk_adds_the_commits_and_the_verdicts(self):
        opening = {"repository": "dzackgarza/project", "branch": "session", "writers": []}
        visit = {"reason": "event", "read": ["the diff"], "findings": [], "actions": [], "unread": ["the chat"]}
        settlement = {"open": [], "next": "Start T003."}
        bare = str(self.place / "github/dzackgarza/project")

        def push(revision):
            self.git("push", "-qf", bare, f"{revision}:refs/heads/session")

        self.refused(self.supervise("opening", opening), "GitHub does not have refs/heads/session")
        start = self.git("rev-parse", "main^")
        push(start)
        self.refused(self.supervise("visit", visit), "File supervision-opening of drive-1 first")
        self.refused(self.supervise("opening", opening, role="reviewer"), "does not file this form")
        self.refused(self.supervise("opening", {**opening, "branch": "--upload-pack=x"}), "")
        self.filed(self.supervise("opening", opening), 1)
        self.refused(self.supervise("opening", opening), "is open already")
        self.refused(self.supervise("visit", {**visit, "verdict": "aligned"}), "")
        self.refused(self.supervise("visit", {**visit, "reason": "all is well"}), "")
        self.refused(self.supervise("visit", visit, commits=[]), "A supervision form holds")

        push(self.credited)
        self.filed(self.supervise("visit", visit), 2)
        self.filed(self.supervise("visit", visit), 3)
        self.filed(self.request(), 4)
        self.filed(self.review(request=4), 5)
        self.filed(self.supervise("settlement", settlement, place="settle"), 6)
        self.filed(self.review(request=4, model="fixture/two"), 7)
        self.filed(self.supervise("settlement", settlement, place="settle"), 8)
        push(start)
        self.filed(self.supervise("visit", visit), 9)

        opened, first, second, _, _, half, _, whole, back = clerk_fixture.entries(self.place)
        self.assertEqual((opened["revision"], opened["commits"]), (start, []))
        self.assertEqual((first["commits"], first["rewritten"]), ([self.revision, self.credited], False))
        self.assertEqual(second["commits"], [])
        unread = {"commit": self.credited, "outcome": "not reviewed"}
        self.assertEqual(half["commits"], [{"commit": self.revision, "outcome": "not reviewed"}, unread])
        self.assertEqual(whole["commits"], [{"commit": self.revision, "request": 4, "outcome": "aligned"}, unread])
        self.assertEqual((back["revision"], back["commits"], back["rewritten"]), (start, [], True))

    def test_documents_are_judged_by_the_rules_before_their_run(self):
        text = "The reader sees a.txt.\n"
        subject = self.subject(phase="spec", revision=None, files={"spec.md": hashlib.sha256(text.encode()).hexdigest()})
        for number, runs in enumerate((["run-1"], ["run-2"]), 1):
            form = {"subject": {**subject, "runs": runs}, "files": {"spec.md": text}}
            self.filed(clerk_fixture.file(self.place, "worker", "request", form), number)
        changed, untouched = (entry["facts"] for entry in clerk_fixture.entries(self.place))
        self.assertEqual((changed["base"], changed["commits"]), (self.git("rev-parse", "main^"), [self.revision]))
        self.assertEqual((untouched["base"], untouched["commits"]), (self.revision, []))

    def test_the_outcome_follows_from_the_answer(self):
        self.filed(self.request(), 1)
        missing = json.loads(json.dumps(ALIGNED))
        missing["requirements"][0]["path"] = "absent.txt"
        self.filed(self.review(answer=missing), 2)
        self.assertEqual(clerk_fixture.entries(self.place)[1]["outcome"], "adverse")

    def test_what_a_reviewer_cannot_see_is_named_and_does_not_refuse_the_work(self):
        self.filed(self.request(), 1)
        unseen = {"requirement": "The hosted run is green.", "source": "issue", "status": "unverified"}
        both = json.loads(json.dumps(ALIGNED))
        both["requirements"].append({**unseen, "unseen": "command"})
        self.filed(self.review(answer=both), 2)
        entry = clerk_fixture.entries(self.place)[1]
        self.assertEqual(entry["outcome"], "aligned")
        self.assertEqual([item["requirement"] for item in entry["unverified"]], [unseen["requirement"]])
        self.assertIn("orchestrator", entry["unverified"][0]["check"])
        self.filed(self.review(model="fixture/two", answer={**both, "requirements": [{**unseen, "unseen": "place"}]}), 3)
        self.assertEqual(clerk_fixture.entries(self.place)[2]["outcome"], "adverse")

    def test_an_unverified_requirement_without_a_reason_refuses_the_work(self):
        self.filed(self.request(), 1)
        doubted = json.loads(json.dumps(ALIGNED))
        doubted["requirements"].append({"requirement": "r", "source": "s", "status": "unverified"})
        self.filed(self.review(answer=doubted), 2)
        self.assertEqual(clerk_fixture.entries(self.place)[1]["outcome"], "adverse")

    def test_a_later_review_settles_each_earlier_holding_finding(self):
        self.filed(self.request(), 1)
        held = {**ALIGNED, "verdict": "tasks_appended", "findings": [
            {"id": "F1", "holding": True, "source": "s", "finding": "f", "correction": "c"}]}
        self.filed(self.review(answer=held), 2)
        self.filed(self.request(request="1" * 64), 3)
        self.assertEqual(clerk_fixture.entries(self.place)[2]["earlier"], [1])
        shown = ALIGNED["requirements"][0]["path"]
        settled = [{"review": 2, "id": "F1", "settled": True, "path": shown, "line": 1}]
        cases = ([{**settled[0], "settled": False}], [{**settled[0], "path": "absent.txt"}])
        for number, earlier in enumerate(cases):
            with self.subTest(earlier=earlier):
                self.filed(self.request(request=f"{number + 2}" * 64), 4 + 2 * number)
                self.filed(self.review(request=4 + 2 * number, answer={**ALIGNED, "earlier": earlier}), 5 + 2 * number)
                self.assertEqual(clerk_fixture.entries(self.place)[-1]["outcome"], "adverse")
        for earlier in ([], [{**settled[0], "id": "F2"}]):
            with self.subTest(earlier=earlier):
                self.refused(self.review(request=3, answer={**ALIGNED, "earlier": earlier}), "F1 of review 2")
        self.filed(self.review(request=3, answer={**ALIGNED, "earlier": settled}), 8)
        self.assertEqual(clerk_fixture.entries(self.place)[-1]["outcome"], "aligned")

    def test_a_finding_left_open_in_a_document_comes_to_the_reviewer_of_the_finished_work(self):
        def judged(asked, number, *answers):
            self.filed(asked, number)
            for added, answer in enumerate(answers, 1):
                model = ("fixture/one", "fixture/two")[added - 1]
                self.filed(self.review(request=number, answer=answer, model=model), number + added)

        held = {**ALIGNED, "verdict": "tasks_appended", "findings": [
            {"id": "F1", "holding": True, "source": "s", "finding": "f", "correction": "c"}]}
        judged(self.document("design", "First.\n"), 1, held, held)
        judged(self.document("spec", "First.\n"), 4, ALIGNED, ALIGNED)
        judged(self.document("design", "Other.\n", runs=["run-7"], unit="dzackgarza/project#7"), 7, held, held)
        judged(self.document("analysis", "First.\n"), 10)
        judged(self.request(), 11)
        for number in (10, 11):
            self.assertEqual(self.earlier(number), [1])
        self.refused(self.review(request=11), "F1 of review 2", "F1 of review 3")
        shown = ALIGNED["requirements"][0]["path"]
        settled = [{"review": number, "id": "F1", "settled": True, "path": shown, "line": 1} for number in (2, 3)]
        self.filed(self.review(request=11, answer={**ALIGNED, "earlier": [{**entry, "settled": False} for entry in settled]}), 12)
        self.assertEqual(clerk_fixture.entries(self.place)[-1]["outcome"], "adverse")
        judged(self.request(request="1" * 64), 13, {**ALIGNED, "earlier": settled})
        self.assertEqual(clerk_fixture.entries(self.place)[-1]["outcome"], "aligned")

    def test_an_unfinished_review_is_short_and_leaves_the_request_open(self):
        self.filed(self.request(), 1)
        self.filed(
            clerk_fixture.file(self.place, "reviewer", "review", {"request": 1, "unfinished": "No model answered."}), 2
        )
        self.filed(self.review(), 3)

    def test_a_model_that_the_commits_credit_does_not_review_them(self):
        self.filed(self.request(runs=["run-9"], revision=self.credited), 1)
        self.assertEqual(clerk_fixture.entries(self.place)[0]["facts"]["writers"], ["Kimi K3.1 Pro"])
        self.refused(self.review(model="moonshotai/kimi-k3.1-pro"), "does not review the work")
        self.filed(self.review(), 2)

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

    def assign(self, role="worker", duty="task", **changes):
        form = {
            "repository": "dzackgarza/project", "role": duty, "work_unit": "specs/001:T002",
            "feature": "specs/001", "domain": "software", "authority": ACCEPTANCE, "tasks": ["T002"],
            "plan_revision": self.revision, **changes,
        }
        return clerk_fixture.file(self.place, role, "assign", form)

    def accept(self, revision=None):
        clerk_fixture.publish(self.place, ACCEPTANCE, f"Reviewed revision: `{revision or self.revision}`")

    def test_the_clerk_files_an_assignment_of_open_tasks_of_an_accepted_plan(self):
        self.refused(self.assign(), "GitHub did not give")
        self.accept("0" * 40)
        self.refused(self.assign(), "does not name the plan revision")
        self.accept()
        self.refused(self.assign(role="reviewer"), "does not file this form")
        self.refused(self.assign(tasks=["T001"], work_unit="specs/001:T001"), "T001 is not an open task")
        self.refused(self.assign(work_unit="specs/001:T003"), "FEATURE:TASKS")
        self.refused(self.assign(authority="the owner said so"), "is not an issue, an issue comment")
        self.refused(self.assign(authority=ACCEPTANCE.replace("project", "other")), "is not an issue, an issue comment")
        plan = f"https://github.com/dzackgarza/project/blob/{self.revision}/specs/001/tasks.md#L2"
        self.refused(self.assign(authority=plan), "not its acceptance")
        self.filed(self.assign(), 1)
        self.filed(self.assign(), 1)
        self.assertEqual(len(clerk_fixture.entries(self.place)), 1)
        statement = {"duty": "planner", "work_unit": "specs/001:T002:statement", "domain": "mathematical-research"}
        self.filed(self.assign(authority=plan, **statement), 2)

    def test_a_run_takes_only_an_allocation_that_the_clerk_filed(self):
        subprocess.run(["git", "remote", "add", "origin", "https://github.com/dzackgarza/project"], cwd=self.work)
        self.accept()
        env = {
            **os.environ, "CLERK_FIXTURE": str(self.place), "REVIEW_ROLE": "task",
            "REVIEW_WORK_UNIT": "specs/001:T002", "REVIEW_FEATURE": "specs/001", "REVIEW_DOMAIN": "software",
            "REVIEW_AUTHORITY": ACCEPTANCE, "REVIEW_TASKS": "T002", "REVIEW_PLAN": self.revision,
        }

        def review(*arguments, **changes):
            return subprocess.run(
                [clerk_fixture.BINARY, "review", *arguments], cwd=self.work, env={**env, **changes},
                capture_output=True, text=True,
            )

        fields = ["dzackgarza/project", "task", "specs/001:T002", "specs/001", "software", ACCEPTANCE, "T002"]
        filed = review("authorize", *fields, self.revision)
        self.assertEqual(filed.returncode, 0, filed.stderr)
        token = filed.stdout.strip()
        passed = review("check-plan", REVIEW_ALLOCATION=token)
        self.assertEqual(passed.returncode, 0, passed.stderr)
        self.refused(review("check-plan", REVIEW_ALLOCATION=token, REVIEW_DOMAIN="research-infrastructure"),
            "does not name this repository", "flow review authorize")

        def carried(change):
            parts = json.loads(base64.urlsafe_b64decode(token))
            change(parts)
            return base64.urlsafe_b64encode(json.dumps(parts).encode()).decode()

        def written(parts):
            parts["entry"] = parts["entry"].replace("software", "research-infrastructure")

        self.refused(review("check-plan", REVIEW_ALLOCATION=carried(written), REVIEW_DOMAIN="research-infrastructure"),
            "not an assignment that the clerk filed", "--allocation TOKEN")

        other = self.place / "other"
        clerk_fixture.establish(other)

        def signed(parts):
            entry = other / "entry.json"
            entry.write_text(parts["entry"])
            subprocess.run(["gpg", "--homedir", str(other / "home/.gnupg"), "--batch", "--armor", "--detach-sign",
                str(entry)], check=True, capture_output=True)
            parts["signature"] = (other / "entry.json.asc").read_text()

        self.refused(review("check-plan", REVIEW_ALLOCATION=carried(signed)), "not an assignment that the clerk filed")
        self.filed(self.request(), 2)

        def request(parts):
            parts["entry"], parts["signature"] = self.entry(2).read_text(), self.entry(2, ".asc").read_text()

        self.refused(review("check-plan", REVIEW_ALLOCATION=carried(request)), "does not name this repository")


if __name__ == "__main__":
    unittest.main()
