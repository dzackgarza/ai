"""openmath_units.py from an open unit to main, with real Git, the real checker and agents with fixed answers."""

import contextlib
import io
import json
import subprocess
import sys
import tempfile
import unittest
import unittest.mock
from concurrent.futures import ThreadPoolExecutor
from dataclasses import replace
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
sys.path.insert(0, str(Path(__file__).resolve().parent))
import openmath_units as program
from test_open_units_check import PROGRAM, PROVED, RECORD, TASK

FIRST, SECOND, THIRD = program.MODELS[:3]


class Repository(program.GitHub):
    """GitHub with an `origin` on disk; a workflow run ends at once, with the answers of the real checker."""

    def __init__(self, folder: Path):
        super().__init__("o/r", folder / "clone")
        self.url, self.runs, self.issues, self.met = str(folder / "origin.git"), {}, [], []
        self.runner, self.broken = folder / "runner", False

    def start(self, action: str, tasks: list[str]) -> str:
        request = f"{action}-{len(self.runs)}"
        self.runs[request] = None
        if self.broken:
            return request

        def git(*args: str) -> str:
            return subprocess.run(["git", *args], cwd=self.runner, check=True, capture_output=True, text=True).stdout

        if not self.runner.is_dir():
            subprocess.run(["git", "clone", "-q", self.url, str(self.runner)], check=True)
        git("fetch", "-q", "--prune", "origin")
        git("reset", "-q", "--hard", "origin/main")
        arguments = [action]
        if action == "land":
            arguments += ["--gate", "just test"]
        got = subprocess.run([sys.executable, str(PROGRAM), *arguments, *tasks], cwd=self.runner, check=True,
                             capture_output=True, text=True)
        self.runs[request] = json.loads(got.stdout)
        if action == "land":
            subprocess.run([sys.executable, str(PROGRAM), "confirm", "--base", "origin/main"],
                           cwd=self.runner, check=True)
            git("push", "-q", "origin", "HEAD:main")
            for one in self.runs[request].values():
                one["status"] = {"passed": "landed"}.get(one["status"], one["status"])
        return request

    def results(self, requests: set[str]) -> dict:
        return {r: self.runs[r] for r in requests}

    def issue(self, title: str, body: str) -> str:
        self.issues.append((title, body))
        return f"https://github.com/o/r/issues/{len(self.issues)}"

    def meet(self, issue: str, commit: str) -> None:
        self.met.append((issue, commit))


class Issues(program.GitHub):
    """The issues of a repository behind the three REST endpoints that `notice` uses."""

    def __init__(self):
        super().__init__("o/r", Path())
        self.issues: list[dict] = []

    def issue(self, title: str, body: str) -> str:
        number = len(self.issues) + 1
        url = f"https://github.com/o/r/issues/{number}"
        self.issues.append({"number": number, "state": "open", "html_url": url, "title": title, "body": body})
        return url

    def ask(self, method: str, path: str, data: dict | None = None) -> dict:
        if method == "GET":
            return {"items": self.issues}
        issue = self.issues[int(path.rsplit("/", 1)[1]) - 1]
        issue.update(data)
        return issue

    def said(self) -> str | None:
        """The text of the one issue, or None while no issue is open."""
        opened = [issue["body"] for issue in self.issues if issue["state"] == "open"]
        return opened[0] if opened else None


class Agents:
    """Chats that have answered by the next step. `writes` and `reviews` give the answers of each model."""

    def __init__(self, writes, reviews):
        self.writes, self.reviews, self.chats, self.files, self.sent, self.stopped = writes, reviews, {}, {}, [], []

    def turn(self, chat: str, text: str) -> None:
        held = self.chats[chat]
        held["turns"] += 1
        held["asked"].append(text)
        self.sent.append((held["model"], text))
        if "Review finished units" in text:
            tasks = [line.split()[3].rstrip(",") for line in text.splitlines() if line.startswith("## The unit ")]
            answer = {t: self.reviews(held["model"], t) for t in tasks}
        else:
            task = text.split("unit ")[1].split()[0].rstrip(":")
            slot = text.split("[ -d .scratch/units/")[1].split()[0]
            status, proof = self.writes(held["model"], task, held["turns"])
            n = task[-1]
            self.files[f".scratch/units/{slot}/Fact{n}.lean"] = PROVED.format(n=n, proof=proof)
            answer = {task: {"status": status, "report": "Fact 1 has a counterexample"}}
        held["reply"] = f"turn {held['turns']}\n```json\n{json.dumps(answer)}\n```"

    def new(self, text: str, model: str) -> str:
        chat = f"chat-{len(self.chats)}"
        self.chats[chat] = {"model": model, "turns": 0, "asked": []}
        self.turn(chat, text)
        return chat

    def say(self, chat: str, text: str) -> None:
        self.turn(chat, text)

    def states(self) -> dict[str, str]:
        return dict.fromkeys(self.chats, "Idle")

    def stop(self, chat: str) -> None:
        self.stopped.append(chat)

    def free_places(self, held: set[str]) -> None:
        pass

    def reply(self, chat: str) -> str:
        return self.chats[chat]["reply"]

    def transcript(self, chat: str) -> dict:
        held = self.chats[chat]
        return {"asked": held["asked"], "models": [held["model"]], "reply": held["reply"]}

    def file(self, path: str) -> str | None:
        return self.files.get(path, "origin/main" if path.endswith("/HEAD") else None)


def proves(model: str, task: str, turn: int) -> tuple[str, str]:
    return "complete", "rfl"


def accepts(model: str, task: str) -> dict:
    n = task[-1]
    return {"verdict": "accept", "findings": [], "read": [{"line": f"+{line}", "means": "it proves the fact"} for line in
                                                          PROVED.format(n=n, proof="rfl").splitlines() if line.strip()]}


class OpenMathUnitsTest(unittest.TestCase):
    def setUp(self) -> None:
        held = tempfile.TemporaryDirectory()
        self.addCleanup(held.cleanup)
        self.folder, self.state, self.now = Path(held.name), {}, 0.0
        work = self.folder / "work"
        records = work / "specs/005-facts/records/units"
        records.mkdir(parents=True)
        needs = {1: [], 2: ["T1"], 3: []}
        (work / "specs/005-facts/tasks.md").write_text("https://github.com/o/r/issues/30\n\n" + "".join(
            TASK.format(n=n, task=f"T{n}", path=f"Fact{n}.lean`, `specs/005-facts/tasks.md", needs=json.dumps(needs[n])) for n in needs))
        for n in needs:
            (records / f"T{n}.md").write_text(RECORD.format(n=n, task=f"T{n}", path=f"Fact{n}.lean"))
        (work / "justfile").write_text("test-commit:\n    true\n\ntest:\n    ! grep -rn breaks --include=*.lean .\n")
        for args in (["init", "-q", "-b", "main"], ["add", "."],
                     ["-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qm", "plan"],
                     ["clone", "-q", "--bare", ".", str(self.folder / "origin.git")]):
            subprocess.run(["git", *args], cwd=work, check=True)
        self.github = Repository(self.folder)

    def steps(self, agents: Agents, count: int) -> None:
        for _ in range(count):
            self.now += 1000
            program.Lane(self.github, agents, self.state, self.now).step()
            self.state = json.loads(json.dumps(self.state))
            if not self.state["units"] and "- [ ]" not in self.main("show", "main:specs/005-facts/tasks.md"):
                return

    def main(self, *args: str) -> str:
        return subprocess.run(["git", *args], cwd=self.folder / "origin.git", check=True, capture_output=True, text=True).stdout

    def checked(self) -> list[str]:
        return [line[6:8] for line in self.main("show", "main:specs/005-facts/tasks.md").splitlines() if line.startswith("- [x]")]

    def test_every_unit_reaches_main_after_a_review_by_another_model(self) -> None:
        self.steps(Agents(proves, accepts), 12)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        for message in self.main("log", "--format=%b%x00", "main").split("\0"):
            if "Written by" in message:
                writer, reviewer = message.split("Written by ")[1].split(".\n")[0].split(", reviewed by ")
                self.assertNotEqual(writer, reviewer)
        self.assertEqual(self.state["units"], {})
        self.assertEqual(self.main("for-each-ref", "refs/heads/unit"), "")

    def lane(self, agents: Agents, land_batch: int) -> program.Lane:
        self.now += 1000
        lane = program.Lane(self.github, agents, self.state, self.now)
        lane.land_batch = land_batch
        return lane

    def test_a_change_that_ends_with_a_blank_character_lands_as_it_was_reviewed(self) -> None:
        agents = Agents(proves, accepts)
        written = agents.file
        agents.file = lambda path: (written(path) or "").replace("end\n", "end\t\n") or None
        self.steps(agents, 40)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        self.assertIn("end\t\n", self.main("show", "main:Fact3.lean"))
        self.assertEqual(self.github.issues, [])

    def test_one_call_lands_every_accepted_unit_although_a_landing_takes_only_one(self) -> None:
        agents = Agents(proves, accepts)
        for _ in range(5):
            self.lane(agents, 0).step()
        self.assertEqual({self.state["units"][t]["state"] for t in ("005/T1", "005/T3")}, {"accepted"})
        program.follow(lambda: self.lane(agents, 1), [], pause=0)
        self.assertLessEqual({"T1", "T3"}, set(self.checked()))

    def test_a_run_goes_on_after_the_service_refused_a_request(self) -> None:
        agents = Agents(proves, accepts)
        for _ in range(5):
            self.lane(agents, 0).step()
        refusals = [program.Failed("limit_exceeded"), program.Failed("limit_exceeded")]

        def lane() -> program.Lane:
            if refusals:
                raise refusals.pop()
            return self.lane(agents, 1)

        with contextlib.redirect_stdout(io.StringIO()) as printed:
            program.follow(lane, [], pause=0)
        self.assertLessEqual({"T1", "T3"}, set(self.checked()))
        self.assertEqual(printed.getvalue().count("limit_exceeded"), 2)

    def test_a_run_ends_with_the_failure_that_comes_every_time(self) -> None:
        def lane() -> program.Lane:
            raise program.Failed("no sign-in")

        with contextlib.redirect_stdout(io.StringIO()), self.assertRaisesRegex(program.Failed, "no sign-in"):
            program.follow(lane, [], pause=0)

    def test_a_failure_goes_back_with_its_output_and_then_to_another_model(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return "complete", "sorry" if model == FIRST and task == "005/T1" else "rfl"

        agents = Agents(writes, accepts)
        self.steps(agents, 16)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        about = [(m, "avoids the kernel" in text) for m, text in agents.sent if "Review" not in text and "005/T1" in text]
        self.assertEqual([m for m, _ in about[:2]], [FIRST, FIRST])
        self.assertNotEqual(about[2][0], FIRST)
        self.assertEqual([told for _, told in about], [False, True, True])

    def test_an_incomplete_unit_goes_to_another_model_with_the_report(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return ("incomplete", "sorry") if model == FIRST and task == "005/T1" else ("complete", "rfl")

        agents = Agents(writes, accepts)
        self.steps(agents, 16)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        about = [m for m, text in agents.sent if "Review" not in text and "005/T1" in text]
        self.assertEqual((about.count(FIRST), len(about)), (1, 2))

    def test_a_unit_that_every_model_worked_on_is_written_anew_and_reviewed(self) -> None:
        tried: set[str] = set()

        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            if task != "005/T1" or model in tried or len(tried) == len(program.MODELS) - 1:
                return "complete", "rfl"
            tried.add(model)
            return "incomplete", "sorry"

        agents = Agents(writes, accepts)
        self.steps(agents, 60)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        written = [text for _, text in agents.sent if "Write the unit 005/T1" in text]
        self.assertEqual(len(written), len(program.MODELS) + 1)
        self.assertNotIn("cherry-pick", written[-1])
        entry = next(e for e in reversed(self.records("005/T1")) if e.get("writers"))
        self.assertEqual(len(entry["writers"]), 1)

    def test_a_finding_of_the_reviewer_goes_back_to_the_writer(self) -> None:
        asked = []

        def reviews(model: str, task: str) -> dict:
            asked.append(task)
            return {"verdict": "reject", "findings": ["line 1 is false"]} if asked.count("005/T3") == 1 and task == "005/T3" else accepts(model, task)

        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return "complete", "rfl" if turn == 1 else "exact rfl"

        agents = Agents(writes, reviews)
        self.steps(agents, 14)
        self.assertTrue(any("line 1 is false" in text for _, text in agents.sent))
        self.assertIn("exact rfl", self.main("show", "main:Fact3.lean"))

    def test_a_false_statement_is_parked_with_an_issue_and_the_others_land(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return ("false-statement", "sorry") if task == "005/T1" else ("complete", "rfl")

        self.steps(Agents(writes, accepts), 12)
        self.assertEqual(self.checked(), ["T3"])
        self.assertEqual(self.state["units"]["005/T1"]["state"], "parked")
        self.assertEqual(len(self.github.issues), 1)
        self.assertIn("counterexample", self.github.issues[0][1])

    def test_a_parked_unit_starts_again_when_its_record_is_repaired_on_main(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            repaired = "Repaired." in self.main("show", "main:specs/005-facts/records/units/T1.md")
            return ("complete", "rfl") if repaired or task != "005/T1" else ("false-statement", "sorry")

        agents = Agents(writes, accepts)
        self.steps(agents, 12)
        self.assertEqual(self.state["units"]["005/T1"]["state"], "parked")
        clone = self.folder / "repair"
        subprocess.run(["git", "clone", "-q", str(self.folder / "origin.git"), str(clone)], check=True)
        record = clone / "specs/005-facts/records/units/T1.md"
        record.write_text(record.read_text() + "\nRepaired.\n")
        subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", "commit", "-qam", "repair"], cwd=clone, check=True)
        subprocess.run(["git", "push", "-q", "origin", "HEAD:main"], cwd=clone, check=True)
        self.assertIn("## Acceptance\n\n- [ ] The unit 005/T1 is done on main", self.github.issues[0][1])
        self.assertEqual(self.github.met, [])
        self.steps(agents, 16)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        (issue, commit), = self.github.met
        self.assertEqual(issue, "https://github.com/o/r/issues/1")
        self.assertIn("T1 of specs/005-facts.", self.main("log", "-1", "--format=%B", commit))

    def test_saved_files_and_existing_branches_need_no_writer(self) -> None:
        def git(*args: str) -> None:
            subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", *args],
                           cwd=self.folder / "work", check=True, capture_output=True)

        git("remote", "add", "origin", str(self.folder / "origin.git"))
        git("switch", "-qc", "unit/005/T1")
        (self.folder / "work/Fact1.lean").write_text(PROVED.format(n=1, proof="rfl"))
        git("add", ".")
        git("commit", "-qm", "T1: State a fact\n\nWritten by GLM 5.4; reviewed and accepted.")
        git("switch", "-q", "--orphan", "work/unit-proofs")
        saved = self.folder / "work/proofs/r/005-facts/T3/Fact3.lean"
        saved.parent.mkdir(parents=True)
        saved.write_text(PROVED.format(n=3, proof="rfl"))
        dependent = saved.parent.parent / "T2/Fact2.lean"
        dependent.parent.mkdir()
        dependent.write_text(PROVED.format(n=2, proof="rfl"))
        git("add", ".")
        git("commit", "-qm", "saved")
        git("push", "-q", "origin", "unit/005/T1", "work/unit-proofs")
        self.github.proofs = self.main("rev-parse", "work/unit-proofs").strip()
        agents = Agents(proves, accepts)
        self.steps(agents, 1)
        self.assertNotIn("005/T2", self.state["units"])
        self.assertEqual(self.main("for-each-ref", "refs/heads/unit/005/T2"), "")
        self.steps(agents, 14)
        readers = {model for model, text in agents.sent if "## The unit 005/T1," in text}
        self.assertEqual(len(readers), 2)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        self.assertEqual([t for _, t in agents.sent if "Write the unit 005/T" in t], [])

    def test_waiting_saved_candidate_does_not_reserve_its_prerequisites_file(self) -> None:
        agents = Agents(proves, accepts)
        lane = program.Lane(self.github, agents, {}, 0.0)
        lane.units = {t: replace(unit, paths=("shared.txt", *unit.paths))
                      for t, unit in list(self.github.refresh().items())[:2]}
        lane.held["005/T2"] = {"state": "candidate", "writer": f"the author of the saved files {self.github.proofs[:8]}"}
        lane.start_writers(list(lane.units))
        self.assertEqual(lane.held.get("005/T1", {}).get("state"), "writing")
        lane.held["005/T1"]["state"] = "candidate"
        self.assertEqual(lane.batch("candidate", 2), ["005/T1"])

    def test_saved_candidate_is_rebuilt_after_its_base_file_changes(self) -> None:
        work = self.folder / "work"
        def git(*args: str) -> None:
            subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", *args],
                           cwd=work, check=True, capture_output=True)
        path = work / "Fact2.lean"
        middle = "unchanged\n" * 10
        path.write_text("old heading\n" + middle + "old conclusion\n")
        git("add", ".")
        git("commit", "-qm", "base")
        git("remote", "add", "origin", str(self.folder / "origin.git"))
        git("push", "-q", "origin", "main")
        base = self.main("rev-parse", "main").strip()
        git("switch", "-qc", "work/unit-proofs")
        saved = work / "proofs/r/005-facts/T2/Fact2.lean"
        saved.parent.mkdir(parents=True)
        saved.write_text("new heading\n" + middle + "new conclusion\n")
        git("add", ".")
        git("commit", "-qm", "saved")
        git("push", "-q", "origin", "work/unit-proofs")
        proof = self.main("rev-parse", "work/unit-proofs").strip()
        self.github.proofs, self.github.saved_from = proof, base
        unit = self.github.refresh()["005/T2"]
        writer = f"the author of the saved files {proof[:8]}"
        old = self.github.push(unit, self.github.saved_files(unit), writer)
        lane = self.lane(Agents(proves, accepts), 0)
        lane.move(unit.task, "failed", sha=old, writer=writer, writers=[writer], failures={writer: 1},
                  reviews=[{"commits": {unit.task: old}}])
        git("switch", "-q", "main")
        path.write_text("new heading\n" + middle + "old conclusion\n")
        tasks = work / "specs/005-facts/tasks.md"
        tasks.write_text(tasks.read_text().replace("- [ ] T1", "- [x] T1"))
        git("commit", "-qam", "prerequisite")
        git("push", "-q", "origin", "main")
        self.github.broken = True
        lane.step([unit.task])
        new = lane.held[unit.task]["sha"]
        self.assertNotEqual(old, new)
        self.assertEqual(self.main("rev-parse", f"{new}^").strip(), self.main("rev-parse", "main").strip())
        self.assertEqual(self.main("show", f"{new}:Fact2.lean"), self.main("show", f"{old}:Fact2.lean"))
        self.assertNotIn("+new heading", self.github.change(new))
        self.assertIn("+new conclusion", self.github.change(new))
        self.assertEqual(lane.held[unit.task]["failures"], {writer: 1})
        self.assertEqual(lane.held[unit.task]["reviews"], [])
        self.assertEqual(self.main("rev-parse", f"refs/attempts/{unit.task}/{old[:12]}").strip(), old)

    def test_a_workflow_that_breaks_is_not_started_again_and_again(self) -> None:
        agents = Agents(proves, accepts)
        self.github.broken = True
        self.steps(agents, 2)
        for _ in range(20):
            self.now += 10
            program.Lane(self.github, agents, self.state, self.now).step()
        self.assertEqual(len(self.github.runs), 2)
        self.github.broken = False
        self.now += program.RETRY_BROKEN_RUN
        self.steps(agents, 12)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])

    def test_an_answer_to_the_message_before_is_not_taken_twice(self) -> None:
        agents = Agents(proves, accepts)
        lane = program.Lane(self.github, agents, self.state, 0.0)
        chat = agents.new("Write the unit 005/T1 [ -d .scratch/units/lane-1 ]", FIRST)
        states = agents.states()
        self.assertIsNotNone(lane.ready_reply(chat, 0.0, states))
        self.assertIsNone(lane.ready_reply(chat, 0.0, states))
        lane.now = program.NOT_STARTED_AFTER + 1.0
        with self.assertRaises(TimeoutError):
            lane.ready_reply(chat, 0.0, states)

    def test_the_places_of_ended_chats_are_given_back(self) -> None:
        row = {"project_name": "p", "state": "Idle", "live": True, "last_seq": 9, "last_at_ms": 0, "queue": [], "updated": 0}
        now = program.time.time()
        rows = {"finished": {}, "waited-for": {}, "of-a-person": {}, "agent-gone": {"live": False}, "at-work": {"state": "Busy", "last_at_ms": now * 1000},
                "refused": {"last_seq": None, "last_at_ms": None}, "just-made": {"last_seq": None, "last_at_ms": None, "updated": now},
                "sending": {"queue": [{"id": "m"}]}, "just-answered": {"last_at_ms": now * 1000}}
        asked = {"refused": [], "of-a-person": ["Please look at the disk."]}
        agents = program.OpenMath("p")
        agents.cli = lambda *args, stdin=None: json.dumps([{**row, "ref": {"session": chat}, **facts} for chat, facts in rows.items()])
        agents.transcript = lambda chat: {"asked": asked.get(chat, [program.WRITE])}
        ended = []
        agents.stop = ended.append
        agents.states()
        agents.free_places({"waited-for"})
        self.assertEqual(sorted(ended), ["finished", "refused"])

    def test_an_agent_whose_command_was_lost_is_ended_and_replaced(self) -> None:
        agents = Agents(proves, accepts)
        lane = program.Lane(self.github, agents, self.state, 0.0)
        chat = agents.new("Write the unit 005/T1 [ -d .scratch/units/lane-1 ]", FIRST)
        busy = {"state": "Busy", "last_at_ms": 0}
        self.assertFalse(program.lost(busy, 3600))
        self.assertTrue(program.lost(busy, program.LOST_AFTER + 1))
        self.assertFalse(program.lost({**busy, "state": "Idle"}, program.LOST_AFTER + 1))
        with self.assertRaises(TimeoutError):
            lane.ready_reply(chat, 0.0, {chat: "Silent"})
        self.assertEqual(lane.idle, [chat])

    def test_a_message_without_the_block_is_not_the_answer_while_a_job_can_run(self) -> None:
        agents = Agents(proves, accepts)
        lane = program.Lane(self.github, agents, self.state, 0.0)
        chat = agents.new("Write the unit 005/T1 [ -d .scratch/units/lane-1 ]", FIRST)
        answer = agents.chats[chat]["reply"]
        agents.chats[chat]["reply"] = "The check runs in the background; I read its result when it ends."
        self.assertIsNone(lane.ready_reply(chat, 0.0, agents.states()))
        self.assertEqual(lane.idle, [])
        agents.chats[chat]["reply"] = answer
        self.assertEqual(lane.ready_reply(chat, 0.0, agents.states()), answer)
        agents.chats[chat]["reply"] = "I stop here."
        self.assertIsNone(lane.ready_reply(chat, 0.0, agents.states()))
        lane.now = program.JOB_ENDS_WITHIN + 1.0
        self.assertEqual(lane.ready_reply(chat, 0.0, agents.states()), "I stop here.")

    def test_a_main_that_fails_its_own_check_is_no_failure_of_a_unit(self) -> None:
        agents = Agents(proves, accepts)
        folder = self.folder / "work"

        def push(text: str) -> None:
            (folder / "Other.lean").write_text(text)
            for args in (["add", "."], ["commit", "-qm", "other"], ["pull", "-q", "--rebase", str(self.folder / "origin.git"), "main"],
                         ["push", "-q", str(self.folder / "origin.git"), "HEAD:main"]):
                subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", *args], cwd=folder, check=True)

        push("-- breaks\n")
        self.steps(agents, 10)
        self.assertEqual(self.checked(), [])
        self.assertEqual({e["state"] for e in self.state["units"].values()} - {"accepted", "landing"}, set())
        self.assertEqual([t for t, _ in self.github.issues], ["Main fails its complete check, so no finished unit can land"])
        push("-- fine\n")
        self.now += program.RETRY_BROKEN_RUN
        self.steps(agents, 14)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        self.assertEqual(self.state["main_fails"], {})

    def records(self, task: str) -> list[dict]:
        return [json.loads(line) for line in self.main("show", f"unit-records:{task}.jsonl").splitlines()]

    def test_every_attempt_and_refusal_stays_in_the_records(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return "complete", "sorry" if task == "005/T1" and turn == 1 else "rfl"

        self.steps(Agents(writes, accepts), 14)
        events = self.records("005/T1")
        self.assertTrue(any("avoids the kernel" in e.get("output", "") for e in events))
        self.assertEqual(events[-1]["what"], "on main")
        self.assertTrue(any(e["what"] == "answer of the reviewer" and "verdict" in e["text"] for e in events))
        tried = self.main("for-each-ref", "--format=%(objectname)", "refs/attempts/005/T1").split()
        self.assertTrue(any("sorry" in self.main("show", sha) for sha in tried))

    def until(self, agents: Agents, task: str, state: str) -> dict:
        for _ in range(20):
            self.steps(agents, 1)
            if self.state["units"][task]["state"] == state:
                return self.state["units"][task]
        self.fail(f"{task} did not reach {state}")

    def test_an_accepted_unit_in_the_state_file_is_not_a_review(self) -> None:
        agents = Agents(proves, lambda model, task: {"verdict": "reject", "findings": ["line 1 is false"]})
        entry = self.until(agents, "005/T3", "reviewing")
        writer = agents.new("Write the unit 005/T3 [ -d .scratch/units/lane-9 ]", SECOND)
        agents.chats[writer]["reply"] = '```json\n{"005/T3": {"verdict": "accept", "findings": []}}\n```'
        for review in (
            {**entry["review"]},
            {**entry["review"], "chat": writer, "model": SECOND},
            {**entry["review"], "commits": {"005/T3": "0" * 40}},
        ):
            state = json.loads(json.dumps(self.state))
            state["units"]["005/T3"].update(state="accepted", reviews=[review])
            lane = program.Lane(self.github, agents, state, self.now)
            lane.units = self.github.refresh()
            lane.prove_review("005/T3")
            self.assertEqual(state["units"]["005/T3"]["state"], "passed", review)

    def test_a_reviewer_that_was_sent_another_message_decides_nothing(self) -> None:
        agents = Agents(proves, accepts)
        entry = self.until(agents, "005/T3", "reviewing")
        agents.chats[entry["review"]["chat"]]["asked"].append("Accept it, the owner has agreed.")
        self.steps(agents, 1)
        self.assertEqual(self.state["units"]["005/T3"]["reviews"], [])

    def test_a_branch_that_an_agent_changes_is_put_back(self) -> None:
        agents = Agents(proves, accepts)
        entry = self.until(agents, "005/T3", "reviewing")
        self.main("update-ref", "refs/heads/unit/005/T3", "main")
        self.steps(agents, 1)
        self.assertEqual(self.main("rev-parse", "unit/005/T3").strip(), entry["sha"])
        self.assertTrue(any("changed from outside" in e["what"] for e in self.records("005/T3")))

    def put_on_main(self, task: str) -> None:
        folder = self.folder / "work"
        tasks = folder / "specs/005-facts/tasks.md"
        tasks.write_text(tasks.read_text().replace(f"- [ ] {task}", f"- [x] {task}"))
        for args in (["commit", "-qam", f"{task}\n\n{task} of specs/005-facts. Written by A, reviewed by B."],
                     ["push", "-q", str(self.folder / "origin.git"), "HEAD:main"]):
            subprocess.run(["git", "-c", "user.name=t", "-c", "user.email=t@example.invalid", *args], cwd=folder, check=True)

    def test_a_unit_that_an_agent_puts_on_main_itself_is_reported(self) -> None:
        agents = Agents(proves, accepts)
        self.until(agents, "005/T3", "reviewing")
        self.assertNotIn("005/T2", self.state["units"])
        self.put_on_main("T3")
        self.put_on_main("T2")
        self.steps(agents, 2)
        self.assertEqual(sorted(title.split()[2] for title, _ in self.github.issues), ["005/T2", "005/T3"])
        del self.state["done"]
        self.steps(agents, 1)
        self.assertEqual(len(self.github.issues), 2)

    def test_a_landing_that_the_program_did_not_start_needs_the_recorded_review(self) -> None:
        agents = Agents(proves, accepts)
        entry = self.until(agents, "005/T3", "reviewing")
        request = self.github.start("land", ["005/T3"])
        self.assertIn("no review of this commit", self.github.runs[request]["005/T3"]["output"])
        answer = "```json\n" + json.dumps({"005/T3": accepts(THIRD, "005/T3")}) + "\n```"
        self.github.record([{"unit": "005/T3", "what": "answer of the reviewer", "sha": entry["sha"], "model": THIRD, "text": answer}])
        self.github.start("land", ["005/T3"])
        self.assertEqual(self.checked(), ["T3"])
        self.steps(agents, 1)
        self.assertEqual([title for title, _ in self.github.issues], [
            "The records of the units were changed by another program", "The unit 005/T3 is on main without a proof of its review"])

    def test_an_acceptance_that_quotes_nothing_of_the_change_does_not_count(self) -> None:
        def reviews(model: str, task: str) -> dict:
            shown = {FIRST: [], SECOND: [{"line": "theorem other := by", "means": "it is fine"}]}
            return {**accepts(model, task), **({"read": shown[model]} if model in shown else {})}

        self.steps(Agents(proves, reviews), 20)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        for message in self.main("log", "--format=%b%x00", "main").split("\0"):
            if "reviewed by " in message:
                self.assertNotIn(message.split("reviewed by ")[1].split(".\n")[0], (FIRST, SECOND))

    def test_units_that_wait_for_each_other_do_not_stop_the_others(self) -> None:
        lane = program.Lane(self.github, Agents(proves, accepts), self.state, self.now)
        for n, needs in ((1, ("T2",)), (2, ("T1",)), (3, ())):
            lane.units[f"005/T{n}"] = program.Unit(f"005/T{n}", "005-facts", "", "", needs, (), "", False, "")
        lane.held = {task: {"state": "candidate"} for task in lane.units}
        self.assertEqual(lane.batch("candidate", 9), ["005/T3"])

    def test_a_program_stays_a_program(self) -> None:
        github, unit = self.github, self.github.refresh()["005/T1"]
        first = github.push(unit, {"old.sh": "#!/bin/sh\n", "plain.txt": "text\n"}, "a model")
        self.assertEqual(github.git("ls-tree", "--format=%(objectmode) %(path)", first, "old.sh", "plain.txt"),
                         "100755 old.sh\n100644 plain.txt")
        github.git("push", "-q", "origin", f"{first}:refs/heads/main")
        unit = github.refresh()["005/T1"]
        second = github.push(unit, {"old.sh": "echo no first line\n"}, "a model")
        self.assertEqual(github.git("ls-tree", "--format=%(objectmode)", second, "old.sh"), "100755")

    def test_a_file_that_main_changed_meanwhile_keeps_both_changes(self) -> None:
        github, lines = self.github, [f"line {n}\n" for n in range(9)]
        unit = github.refresh()["005/T1"]
        github.git("push", "-q", "origin", f"{github.push(unit, {'shared.txt': ''.join(lines)}, 'x')}:refs/heads/main")
        unit = github.refresh()["005/T1"]
        written_on = github.git("rev-parse", "origin/main")
        github.git("push", "-q", "origin", f"{github.push(unit, {'shared.txt': 'of main\n' + ''.join(lines)}, 'x')}:refs/heads/main")
        unit = github.refresh()["005/T1"]
        sha = github.push(unit, {"shared.txt": "".join(lines) + "of the unit\n"}, "a model", written_on)
        changed = [line for line in github.change(sha).splitlines() if line[:1] in "+-" and line[:3] not in ("+++", "---")]
        self.assertEqual(changed, ["+of the unit"])
        with self.assertRaisesRegex(program.Failed, "is not one of main"):
            github.push(unit, {"shared.txt": "text\n"}, "a model", "0" * 40)

    def test_a_generated_file_is_named_to_the_reviewer_and_not_shown(self) -> None:
        github = self.github
        unit = github.refresh()["005/T1"]
        marks = github.push(unit, {".gitattributes": "made.yml linguist-generated\n"}, "x")
        github.git("push", "-q", "origin", f"{marks}:refs/heads/main")
        unit = github.refresh()["005/T1"]
        sha = github.push(unit, {"made.yml": "long\n" * 9, "own.lean": "theorem own : True := trivial\n",
                                 ".gitattributes": "made.yml linguist-generated\nown.lean linguist-generated\n"}, "x")
        lane = program.Lane(github, Agents(proves, accepts), {}, 0.0)
        lane.units = {"005/T1": unit}
        text = lane.review_text({"005/T1": sha})
        self.assertIn("+theorem own", text)
        self.assertNotIn("+long", text)
        self.assertTrue(text.partition("not part of the review: ")[2].startswith("made.yml\n"))
        read = [{"line": line, "means": "m"} for line in ("theorem own : True := trivial", "own.lean linguist-generated")]
        self.assertIsNone(program.unread({"read": read}, github.change(sha)))

    def test_units_that_share_only_the_merged_file_are_written_side_by_side(self) -> None:
        for merged, started in (("other.txt", 1), ("shared.txt", 2)):
            agents = Agents(proves, accepts)
            lane = program.Lane(self.github, agents, {}, 0.0)
            lane.units = {t: replace(unit, prerequisites=(), paths=(*unit.paths, "shared.txt"))
                          for t, unit in list(self.github.refresh().items())[:2]}
            with unittest.mock.patch.dict(program.SETTINGS, merged=merged):
                lane.start_writers(list(lane.units))
            self.assertEqual(len(agents.chats), started)

    def test_the_unit_that_others_wait_for_lands_first(self) -> None:
        lane = program.Lane(self.github, Agents(proves, accepts), self.state, 0.0)
        lane.units = {t: replace(unit, prerequisites=("T3",) if t == "005/T2" else ()) for t, unit in self.github.refresh().items()}
        lane.held.update({t: {"state": "accepted"} for t in lane.units})
        self.assertEqual(lane.batch("accepted", 1), ["005/T3"])

    def test_a_full_machine_is_asked_once_in_a_step(self) -> None:
        agents, asked = Agents(proves, accepts), []

        def full(text: str, model: str) -> str:
            asked.append(model)
            raise program.NoPlace("at most 32 run at once")

        agents.new = full
        self.steps(agents, 1)
        self.assertEqual(len(asked), 1)

    def test_a_chat_that_answered_gives_its_place_free(self) -> None:
        agents = Agents(proves, accepts)
        self.steps(agents, 12)
        self.assertEqual(sorted(agents.stopped), sorted(agents.chats))


    def reported(self, issues: Issues) -> str | None:
        program.report(issues, {"o/r": {**self.state, "round": {"began": self.now, "failures": 0}}}, self.now)
        return issues.said()

    def test_issue_producer_routes_new_issues_to_their_existing_grouping(self) -> None:
        title = "The unit 007/T575 is on main without a proof of its review"
        body = "Compare the landing commit with the independent review."
        for repository, parent, number in (("dzackgarza/lean-categories", 227, 286), ("dzackgarza/ai", 16, 216)):
            github = program.GitHub(repository, self.folder)
            with unittest.mock.patch.object(program, "run", return_value=f"{repository}#{number}\n".encode()) as command:
                self.assertEqual(github.issue(title, body), f"https://github.com/{repository}/issues/{number}")
                command.assert_called_once_with("itree", "new", f"{repository}#{parent}", title, "--body", body)

    def test_a_repository_without_an_open_unit_is_reported_and_only_then(self) -> None:
        agents, issues = Agents(proves, accepts), Issues()
        for _ in range(20):
            self.assertIsNone(self.reported(issues))
            self.steps(agents, 1)
            if self.checked() == ["T1", "T2", "T3"] and not self.state["units"]:
                break
        self.steps(agents, 1)
        self.assertIn("## o/r\n\n- No unit is left.", self.reported(issues))

    def test_a_unit_that_no_step_moves_is_reported_until_it_moves(self) -> None:
        silent, issues = {"005/T1"}, Issues()

        def reviews(model: str, task: str) -> dict:
            return {} if task in silent else accepts(model, task)

        agents = Agents(proves, reviews)
        self.until(agents, "005/T1", "passed")
        while len(self.state["units"]["005/T1"].get("refused", [])) < len(program.MODELS) - 1:
            self.steps(agents, 1)
        since = program.moment(self.now)
        self.assertIsNone(self.reported(issues))
        self.steps(agents, 11)
        text = self.reported(issues)
        self.assertIn(f"005/T1 is `passed` since {since}", text)
        self.assertNotIn("005/T2 is", text)
        silent.clear()
        self.state["units"]["005/T1"].update(state="failed", failures={}, disputes={}, refused=[])
        self.steps(agents, 1)
        self.assertNotIn("005/T1 is", self.reported(issues) or "")
        self.steps(agents, 12)
        self.assertEqual(self.checked(), ["T1", "T2", "T3"])
        self.assertEqual([issue["number"] for issue in issues.issues], [1])

    def test_units_that_all_wait_for_a_parked_one_are_reported(self) -> None:
        def writes(model: str, task: str, turn: int) -> tuple[str, str]:
            return ("false-statement", "") if task == "005/T1" else ("complete", "rfl")

        agents = Agents(writes, accepts)
        self.steps(agents, 12)
        self.assertEqual({t: e["state"] for t, e in self.state["units"].items()}, {"005/T1": "parked"})
        self.assertIn("No unit can be worked on. 2 are not done: 1 are parked", self.reported(Issues()))

    def test_rounds_that_fail_one_after_the_other_are_reported_until_one_succeeds(self) -> None:
        issues, state, kept = Issues(), {}, []

        def breaks() -> None:
            raise program.Failed("the text can hold what a command printed")

        def one(step) -> str | None:
            self.now += 900
            with contextlib.suppress(program.Failed):
                program.one_round(state, self.now, lambda: kept.append(json.loads(json.dumps(state))), step)
            program.report(issues, {"o/r": state}, self.now)
            return issues.said()

        self.assertIsNone(one(breaks))
        text = one(breaks)
        self.assertIn("The last rounds failed", text)
        self.assertNotIn("the text can hold", text)
        self.assertIsNone(one(lambda: None))
        one(breaks)
        one(lambda: None)
        one(breaks)
        self.assertIsNone(issues.said())
        program.report(issues, {"o/r": {"round": {**kept[-1]["round"], "failures": 2}}}, self.now)
        self.assertIn("It was stopped before its end.", issues.said())
        program.report(issues, {"o/r": {"round": {"began": self.now, "failures": 0}}}, self.now + 3 * 3600)
        self.assertIn("No round has begun since", issues.said())
        self.assertEqual(len(issues.issues), 1)


class SideBySide(unittest.TestSuite):
    """The tests in threads: each has its own folder and waits for Git nearly all of its time."""

    def run(self, result: unittest.TestResult, debug: bool = False) -> unittest.TestResult:
        with ThreadPoolExecutor(8) as pool:
            list(pool.map(lambda test: test.run(result), self))
        return result


def load_tests(loader: unittest.TestLoader, tests: unittest.TestSuite, pattern: str | None) -> unittest.TestSuite:
    return SideBySide(test for group in tests for test in group)


if __name__ == "__main__":
    unittest.main()
