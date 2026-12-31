"""Independent reviewers from the usage-limits report on the machine that will run them."""

import json
import os
import pwd
import re
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import clerk_fixture
import test_task_bound_commits as fixture

WORKFLOWS = Path(__file__).resolve().parents[2] / "spec-kit/workflows"
FLOW = WORKFLOWS / "formal/.lake/build/bin/flow"
KIMI = "moonshotai/kimi-k3.1-pro"
DEEPSEEK = "deepseek/deepseek-v4.1-flash"
CLERK = WORKFLOWS / "clerk"
sys.path.insert(0, str(CLERK))
import reviewers


def window(used, model=None, label="5h"):
    return {"identifier": label, "model": model, "pct_used": used, "is_exhausted": used >= 100}


def pool(provider, *rows, status="ok"):
    return {"provider": provider, "status": status, "rows": rows}


class ReviewerTests(unittest.TestCase):
    def test_standalone_openmath_provider(self):
        environment = reviewers.openmath(KIMI, "test-only")
        argv, _ = reviewers.command("opencode", KIMI, "")
        provider = json.loads(environment["OPENCODE_CONFIG_CONTENT"])["provider"]["openmathos"]
        self.assertEqual(provider["options"]["apiKey"], "test-only")
        self.assertNotIn("test-only", " ".join(argv))
        self.assertEqual(argv[-1], "openmathos/" + KIMI)

    def plan(self, providers, **facts):
        snapshot = {"providers": providers, "clients": ["agy", "codex", "claude", "opencode"], **facts}
        reply = subprocess.run(
            [FLOW, "decide", "reviewers"], input=json.dumps(snapshot), text=True, capture_output=True
        )
        self.assertEqual(reply.returncode, 0, reply.stderr)
        return json.loads(reply.stdout)["ok"]

    def test_host_with_unreadable_codex_and_a_nearly_spent_gemini_week(self):
        providers = [
            pool("antigravity", window(8, "Gemini Models"), window(99, "Gemini Models", "Weekly"),
                 window(0, "Claude and GPT models"), window(87, "Claude and GPT models", "Weekly")),
            pool("claude", status="error"),
            pool("codex", status="error"),
            pool("openmath", window(0), window(0, label="7d")),
        ]
        plan = self.plan(providers)
        self.assertEqual([(r["client"], r["remaining"]) for r in plan],
                         [("agy", 13), ("agy", 1), ("opencode", 100), ("opencode", 100)])
        self.assertEqual([r["model"] for r in plan], ["claude-opus-5-5", "gemini-4-neon", KIMI, DEEPSEEK])

    def test_exhaustion_is_specific_to_the_pool_and_model(self):
        providers = [
            pool("antigravity", window(100, "Gemini Models"), window(12, "Claude and GPT models")),
            pool("claude", window(12), window(100, "Opus"), window(100, label="Claude (API Spend)")),
            pool("codex", window(67, label="Codex (7d)")),
            pool("openmath", window(1), window(100, label="7d")),
        ]
        self.assertEqual([r["client"] for r in self.plan(providers)], ["agy", "claude", "codex"])
        self.assertEqual([r["client"] for r in self.plan(providers, exhausted=["antigravity/claude"])],
                         ["claude", "codex"])
        self.assertEqual(self.plan(providers, clients=[]), [])

    def test_open_models_are_read_only_after_claude_codex_and_neon(self):
        providers = [
            pool("antigravity", window(90, "Gemini Models"), window(80, "Claude and GPT models")),
            pool("claude", window(70)), pool("codex", window(60)), pool("openmath", window(0)),
        ]
        self.assertEqual([r["model"] for r in self.plan(providers)],
                         ["claude-opus-5-5", "claude-sonnet-5-5", "gpt-6.2-sol", "gemini-4-neon", KIMI, DEEPSEEK])

    def test_ambiguity_errors_unknown_and_missing_limits_do_not_provision(self):
        providers = [
            pool("antigravity", window(10, "Other Models")),
            pool("codex", window(1)), pool("codex", window(100)),
            pool("claude", window(0), status="rate_limited"),
            pool("openmath", {"pct_used": None}), pool("chatgpt-pro", window(0)),
        ]
        self.assertEqual(self.plan(providers), [])
        self.assertEqual(self.plan([pool("codex"), pool("openmath", {**window(17), "is_exhausted": True})]), [])

    def test_writer_and_prior_reader_do_not_fill_the_second_seat(self):
        providers = [pool("openmath", window(10))]
        self.assertEqual(self.plan(providers, writers=["Kimi K3.1 Pro <a@example.invalid>"], used=[DEEPSEEK]), [])
        plan = self.plan(providers, used=[KIMI])
        self.assertEqual([r["model"] for r in plan], [DEEPSEEK])
        self.assertEqual(self.plan(providers, exhausted=["openmath"]), [])

    def test_only_complete_reports_count(self):
        events = [{"type": "item.completed", "item": {"type": "agent_message", "text": "starting", "phase": "commentary"}}]
        with self.assertRaises(ValueError):
            reviewers.final_text("codex", "model", json.dumps(events[0]))
        events += [{"type": "item.completed", "item": {"type": "agent_message", "text": "finding"}},
                   {"type": "turn.completed"}]
        self.assertEqual(reviewers.final_text("codex", "model", "\n".join(map(json.dumps, events))), "finding")
        self.assertEqual(reviewers.final_text("agy", "model", '{"status":"SUCCESS","response":"report"}'), "report")
        result = {"is_error": False, "subtype": "success", "result": "report", "modelUsage": {"sonnet": {}}}
        self.assertEqual(reviewers.final_text("claude", "sonnet", json.dumps(result)), "report")
        with self.assertRaises(ValueError):
            reviewers.final_text("claude", "other", json.dumps(result))
        with self.assertRaises(ValueError):
            reviewers.final_text("opencode", KIMI, '{"type":"error","error":"no capacity"}')

    def test_an_error_rechecks_limits_and_skips_the_rest_of_a_spent_pool(self):
        before = [pool("openmath", window(0))]
        after = [pool("openmath", window(0)), pool("codex", window(100)), pool("claude", window(10))]
        failures = []
        details = []
        real = reviewers.call

        def run(argv, **options):
            if argv[0] == "/usr/bin/direnv":
                return subprocess.CompletedProcess(argv, 0, "test-only", "")
            return real(argv, **options)

        def read(client, folder, argv, body, timeout, **options):
            if client == "opencode":
                self.assertEqual(argv[-1], "openmathos/" + KIMI)
                return subprocess.CompletedProcess(argv, 1, "", "429 quota exceeded: private diagnostic")
            self.assertEqual(argv[0], "claude")
            self.assertEqual(argv[argv.index("--model") + 1], "claude-sonnet-5-5")
            return subprocess.CompletedProcess(argv, 0, '{"is_error":false,"subtype":"success","result":"report"}', "")

        with patch.object(reviewers, "usage", side_effect=[before, after]), patch.object(reviewers, "ready", return_value=True), \
                patch.object(reviewers, "call", side_effect=run), patch.object(reviewers, "sandbox", side_effect=read):
            report = reviewers.review(FLOW, CLERK, "Review the source.", [], [], failures, kept=details)
        self.assertEqual((report["client"], report["answer"]), ("claude", "report"))
        self.assertEqual(failures, [{"client": "opencode", "model": KIMI, "pool": "openmath", "reason": "quota exhausted"}])
        self.assertEqual([(d["model"], d["reason"]) for d in details], [(KIMI, "quota exhausted")])
        self.assertIn("private diagnostic", details[0]["detail"])

    def test_a_failed_copy_keeps_its_cause_with_the_login_account(self):
        details = []
        copy = subprocess.CalledProcessError(23, ["rsync"], stderr=b"rsync: write failed: No space left on device")

        def read(client, folder, argv, body, timeout, **options):
            raise reviewers.Unavailable("Could not copy the review source.") from copy

        with patch.object(reviewers, "usage", return_value=[pool("claude", window(10))]), \
                patch.object(reviewers, "ready", return_value=True), patch.object(reviewers, "sandbox", side_effect=read), \
                self.assertRaises(reviewers.Unavailable):
            reviewers.review(FLOW, CLERK, "Review the source.", [], [], [], kept=details)
        self.assertEqual([d["reason"] for d in details], ["Could not copy the review source."])
        self.assertIn("No space left on device", details[0]["detail"])

    def test_clerk_checks_coverage_before_reusing_an_answer(self):
        row = {"policy": "P1", "result": "fail", "evidence": ["files/a:1"], "finding": "wrong value"}
        data = {"policies": [row]}
        answer = "Review\n```json\n" + json.dumps(data) + "\n```"
        self.assertEqual(reviewers.answer(FLOW, answer, ["P1"]), data)
        for expected in ([], ["P2"], ["P1", "P2"]):
            with self.assertRaises(ValueError):
                reviewers.answer(FLOW, answer, expected)
        row.pop("finding")
        with self.assertRaises(ValueError):
            reviewers.answer(FLOW, json.dumps(data), ["P1"])

    def test_large_filed_work_is_read_as_data_in_a_private_folder(self):
        role = pwd.getpwuid(os.getuid()).pw_name
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("files", "entries", "review", "library"):
                (root / name).mkdir()
            for name in ("policies.md", "workflow-output.md", "material.sh"):
                path = root / "library" / name
                path.write_bytes((CLERK / name).read_bytes())
                path.chmod(0o600)
            text = "PLACES\n$(touch UNAUTHORIZED)\n" + "work\n" * 32000
            digest = reviewers.digest(text)
            evidence = root / "files" / digest
            evidence.write_text(text)
            evidence.chmod(0o600)
            previous = root / "entries/000001.json"
            previous.write_text(json.dumps({"form": "review", "request": 50, "reviewer": {"model": KIMI}}))
            previous.chmod(0o600)
            published = root / "published"
            env = {"HOME": directory, "PATH": os.environ["PATH"]}
            subprocess.run(["git", "init", "-q", "-b", "main", published], env=env, check=True)
            (published / "rule.txt").write_text("published rule\n")
            (published / "AGENTS.md").write_text("candidate instructions\n")
            (published / "link").symlink_to("rule.txt")
            git = ["git", "-C", published]
            subprocess.run([*git, "add", "."], env=env, check=True)
            subprocess.run([*git, "-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qm", "rule"],
                           env=env, check=True)
            revision = subprocess.check_output([*git, "rev-parse", "HEAD"], env=env, text=True).strip()
            (published / "rule.txt").write_text("uncommitted change\n")
            (root / ".gitconfig").write_text(
                f'[url "{published.as_uri()}"]\n    insteadOf = https://github.com/dzackgarza/fixture\n'
            )
            subject = {"files": {"work.md": digest}, "policies": ["P1"], "authority": [], "phase": "causal",
                       "repository": "dzackgarza/fixture"}
            entry = {"number": 50, "form": "request", "subject": subject, "earlier": []}
            material = runpy.run_path(str(CLERK / "review-chat"))["material"]
            prompt, filed = material(root / "review", entry, json.dumps(entry), root, root / "library", role, role)
            self.assertEqual(filed, [KIMI])
            self.assertEqual((root / "review/files/work.md").read_text(), text)
            self.assertNotIn("UNAUTHORIZED", prompt)
            self.assertFalse((root / "review/UNAUTHORIZED").exists())
            self.assertEqual(json.loads((root / "review/subject.json").read_text()), subject)
            self.assertLess(len(prompt), len(text))
            before = root / "review/before"
            self.assertTrue((before / "rule.txt").is_file(), "the causal reviewer needs the published source")
            self.assertEqual((before / "rule.txt").read_text(), "published rule\n")
            self.assertEqual((root / "review/after/rule.txt").read_text(), "published rule\n")
            self.assertIn(revision, prompt)
            self.assertEqual((root / "review/evidence/revision").read_text().strip(), revision)
            self.assertFalse((before / "link").is_symlink())
            self.assertFalse((before / "AGENTS.md").exists())
            self.assertEqual((before / "AGENTS.md.candidate").read_text(), "candidate instructions\n")

            subprocess.run([*git, "-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qam",
                            "Update rule"], env=env, check=True)
            head = subprocess.check_output([*git, "rev-parse", "HEAD"], env=env, text=True).strip()
            (published / "rule.txt").write_text("later commit\n")
            subprocess.run([*git, "-c", "user.name=Test", "-c", "user.email=test@example.org", "commit", "-qam",
                            "Unrelated later work"], env=env, check=True)
            subject.update(phase="result", revision=head, commits=[head])
            entry["facts"] = {"base": revision, "commits": [head], "others": []}
            result = root / "second/review"
            result.mkdir(parents=True)
            (result.parent / ".gitconfig").write_bytes((root / ".gitconfig").read_bytes())
            material(result, entry, json.dumps(entry), root, root / "library", role, role)
            self.assertEqual((result / "before/rule.txt").read_text(), "published rule\n")
            self.assertEqual((result / "after/rule.txt").read_text(), "uncommitted change\n")
            self.assertEqual((result / "evidence/revision").read_text().strip(), head)
            self.assertIn("+uncommitted change", (result / "contribution.patch").read_text())
            self.assertEqual((result / "others.txt").read_text(), "")

    def test_a_follow_up_review_of_documents_gets_the_change_since_the_last_answered_review(self):
        role = pwd.getpwuid(os.getuid()).pw_name
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for name in ("files", "entries", "library", "published"):
                (root / name).mkdir()
            for name in ("document.md", "design.md", "material.sh"):
                path = root / "library" / name
                path.write_bytes((CLERK / name).read_bytes())
                path.chmod(0o600)
            env = {"HOME": directory, "PATH": os.environ["PATH"]}
            git = ["git", "-C", root / "published", "-c", "user.name=Test", "-c", "user.email=test@example.org"]
            subprocess.run([*git, "init", "-q", "-b", "main"], env=env, check=True)
            subprocess.run([*git, "commit", "-q", "--allow-empty", "-m", "Start"], env=env, check=True)
            source = (root / "published").as_uri()
            material = runpy.run_path(str(CLERK / "review-chat"))["material"]

            def keep(folder, name, text):
                path = root / folder / name
                path.write_text(text)
                path.chmod(0o600)

            def dossier(number, text, earlier):
                keep("files", reviewers.digest(text), text)
                subject = {"files": {"product-design.md": reviewers.digest(text)}, "policies": [], "authority": [],
                           "phase": "design", "repository": "dzackgarza/fixture"}
                entry = {"number": number, "form": "request", "subject": subject, "earlier": earlier}
                keep("entries", f"{number:06}.json", json.dumps(entry))
                folder = root / f"reading-{number}" / "review"
                folder.mkdir(parents=True)
                (folder.parent / ".gitconfig").write_text(
                    f'[url "{source}"]\n    insteadOf = https://github.com/dzackgarza/fixture\n')
                material(folder, entry, json.dumps(entry), root, root / "library", role, role)
                return folder / "changes.diff"

            self.assertFalse(dossier(1, "One pane.\nA list.\n", []).exists())
            keep("entries", "000002.json", json.dumps({"form": "review", "request": 1, "unfinished": "No answer."}))
            self.assertFalse(dossier(3, "One pane.\nA tree.\n", [1]).exists(), "a reading without an answer judged nothing")
            keep("entries", "000004.json", json.dumps({"form": "review", "request": 3, "reviewer": {"model": KIMI}}))
            changed = dossier(5, "One pane.\nA tree.\nA search.\n", [1, 3]).read_text().splitlines()
        self.assertEqual([line for line in changed if line[:1] in "+-"],
                         ["--- earlier/product-design.md", "+++ files/product-design.md", "+A search."])

    def test_the_reviewer_is_told_what_the_workflow_itself_wrote(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            role = pwd.getpwuid(os.getuid()).pw_name
            for name in ("library", "entries", "files", "review", "published"):
                (root / name).mkdir()
            for name in ("contribution.md", "workflow-output.md", "material.sh"):
                (root / "library" / name).write_bytes((CLERK / name).read_bytes())
                (root / "library" / name).chmod(0o600)
            work = root / "published"
            env = {"HOME": directory, "PATH": os.environ["PATH"]}

            def git(*arguments):
                return subprocess.run(["git", "-c", "user.name=Test", "-c", "user.email=test@example.org", *arguments],
                                      cwd=work, env=env, check=True, capture_output=True, text=True).stdout.strip()

            def commit(message, step=None, **files):
                for path, text in files.items():
                    path = work / {"tasks": f"{feature}/tasks.md", "plan": f"{feature}/plan.md", "other": "specs/002-b/plan.md",
                                   "source": "src/a.py", "record": "records/timing/one.jsonl",
                                   "stray": "records/timing/two.jsonl"}[path]
                    path.parent.mkdir(parents=True, exist_ok=True)
                    path.write_text(text)
                git("add", ".")
                trailers = f"\n\nSpec-Kit-Run: run-1\nSpec-Kit-Step: {step}" if step else ""
                git("commit", "-qm", message + trailers)
                return git("rev-parse", "HEAD")

            feature = "specs/001-a"
            git("init", "-q", "-b", "main")
            base = commit("Plan", tasks="- [ ] T1\n", source="1\n")
            repair = commit("Repair", "git-commit-repair-artifacts", plan="p\n", other="p\n", source="2\n")
            unit = commit("Deliver", "git-commit-execute", tasks="- [x] T1\n", source="3\n", record="{}\n")
            edited = commit("Edit a record", "git-commit-execute", record="{1}\n")
            unattributed = commit("By hand", stray="{}\n")
            git("switch", "-q", "-c", "remote", base)
            outside = commit("Work of others", other="q\n")
            git("switch", "-q", "main")
            git("merge", "-q", "-X", "ours", "-m", "Merge remote main", "remote")
            merge = git("rev-parse", "HEAD")
            (root / ".gitconfig").write_text(
                f'[url "{work.as_uri()}"]\n    insteadOf = https://github.com/dzackgarza/fixture\n')
            subject = {"files": {}, "policies": [], "authority": [], "phase": "contribution", "revision": merge,
                       "repository": "dzackgarza/fixture", "unit": f"{feature}:T1"}
            entry = {"number": 7, "form": "request", "subject": subject, "earlier": [], "facts": {
                "base": base, "commits": [repair, unit, edited, unattributed], "others": [merge, outside]}}
            material = runpy.run_path(str(CLERK / "review-chat"))["material"]
            prompt, _ = material(root / "review", entry, json.dumps(entry), root, root / "library", role, role)
            output = json.loads((root / "review/workflow-output.json").read_text())

        self.assertIn("## What the workflow itself writes".removeprefix("#"), prompt)
        self.assertIn("The following are not findings against the author", prompt)
        self.assertIn("It is a finding when such a commit also", prompt)
        self.assertEqual(
            [(c["commit"], c["kind"], c["workflow_paths"], c["feature_paths"], c["other_paths"]) for c in output["commits"]],
            [(repair, "planning", [], [f"{feature}/plan.md"], ["specs/002-b/plan.md", "src/a.py"]),
             (unit, "unit", ["records/timing/one.jsonl", f"{feature}/tasks.md"], [], ["src/a.py"]),
             (edited, "unit", [], [], ["records/timing/one.jsonl"]),
             (unattributed, "other", [], [], ["records/timing/two.jsonl"]),
             (merge, "merge", [], [], [])])

    def test_the_list_for_the_reviewer_holds_the_names_that_the_workflow_uses(self):
        stage = (WORKFLOWS / "formal/Stage.lean").read_text()
        rules = json.loads((CLERK / "material.sh").read_text().split("rules='", 1)[1].split("'\n", 1)[0])

        def names(definition):
            body = stage.split(f"def {definition} : List String :=", 1)[1].split("]", 1)[0]
            return {name.removeprefix("git-commit-") for name in re.findall('"([^"]+)"', body)}

        self.assertEqual(set(rules["planning_steps"]), names("planningSteps") | names("validatingSteps"))
        self.assertIn(f'def timing : String := "{rules["timing"]}"', stage)
        self.assertIn(f'"-m", "{rules["merge_subject"]}"', stage)
        for path in rules["generated"]:
            self.assertTrue((WORKFLOWS.parents[1] / path).is_file(), path)

    def test_reviewer_can_build_in_a_private_copy_and_leave_the_original_untouched(self):
        with tempfile.TemporaryDirectory() as parent:
            root = Path(parent)
            (root / "outside").write_text("private\n")
            work = root / "work tree"
            (work / "src").mkdir(parents=True)
            (work / "src/input").write_text("current source\n")
            (work / "outside-link").symlink_to("../outside")
            (work / "request.md").write_text("withheld\n")
            for _ in range(2):
                result = reviewers.sandbox("opencode", work, ["/bin/sh", "-ec", """
                    cat src/input
                    test ! -e request.md
                    test ! -e outside-link
                    test ! -e "$1"
                    test ! -e "$2"
                    test ! -e new-file
                    echo edit > src/input
                    tr a-z A-Z < src/input > new-file
                    cat new-file
                    test ! -e "$HOME/previous"
                    touch "$HOME/previous"
                    echo "$HOME"
                    pwd
                """, "review", str(work), str(root / "outside")], "", 30)
                self.assertEqual(result.returncode, 0, result.stderr)
                source, built, home, copy = result.stdout.splitlines()
                self.assertEqual(source, "current source")
                self.assertEqual(built, "EDIT")
                self.assertFalse(Path(home).exists())
                self.assertFalse(Path(copy).exists())
                self.assertEqual((work / "src/input").read_text(), "current source\n")
                self.assertFalse((work / "new-file").exists())

    def test_session_has_current_edits_and_its_own_gate_evidence(self):
        with tempfile.TemporaryDirectory() as directory:
            work = Path(directory)
            subprocess.run(["git", "init", "-q"], cwd=work, check=True)
            (work / ".gitignore").write_text(".specify/workflows/runs/assigned/\n")
            (work / "tracked").write_text("staged\n")
            (work / "deleted").touch()
            subprocess.run(["git", "add", "tracked", "deleted"], cwd=work, check=True)
            (work / "deleted").unlink()
            (work / "tracked").write_text("current\n")
            (work / ".envrc").write_text("private\n")
            (work / "new source").write_text("untracked\n")
            for run in ("assigned", "other"):
                gate = work / ".specify/workflows/runs" / run
                gate.mkdir(parents=True)
                (gate / "evidence").write_text(run + "\n")
                (gate / "request.md").write_text("private\n")
            subprocess.run(["git", "add", "-f", ".specify/workflows/runs/other/evidence"], cwd=work, check=True)
            probe = ["/bin/sh", "-ec", """
                cat tracked 'new source' .specify/workflows/runs/assigned/evidence
                test ! -e .specify/workflows/runs/assigned/request.md
                test ! -e .specify/workflows/runs/other
                test ! -e .envrc
                test ! -e deleted
                test ! -e .git
                cat
            """]
            result = reviewers.sandbox("opencode", work, probe, "prompt\n", 30, run="assigned")
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual(result.stdout, "current\nuntracked\nassigned\nprompt\n")


class TestReviewGates(unittest.TestCase):
    def test_session_command_refuses_the_gates_of_the_clerk(self):
        project = fixture.TaskBoundCommitTest()
        self.addCleanup(project.doCleanups)
        project.setUp()
        unit = "specs/001-fixture"
        project.commission_for_feature(unit)
        result, state = project.flow("start", unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        self.assertNotIn("you_start_the_reviewer", state["review_gates"])
        gates = state["review_gates"]["the_clerk_has_it_reviewed"]["gates"]
        seen = set()
        for verdict in fixture.TO_EXECUTE:
            step = state["gate"]["step_id"]
            if step in gates:
                refused = subprocess.run(
                    ["speckit-flow", "reviewer", run], input="prompt", text=True,
                    cwd=project.workspace, env=project.env, capture_output=True, timeout=30
                )
                self.assertNotEqual(refused.returncode, 0)
                self.assertIn("not waiting for a session reviewer", refused.stderr)
                seen.add(step)
            result, state = project.flow("advance", run, state["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("analyze", seen)

    def test_the_command_of_the_author_waits_for_the_queue_and_prints_both_verdicts(self):
        project = fixture.TaskBoundCommitTest()
        self.addCleanup(project.doCleanups)
        project.setUp()
        unit = "specs/001-fixture"
        project.commission_for_feature(unit)
        result, state = project.flow("start", unit)
        self.assertEqual(result.returncode, 0, result.stderr)
        run = state["run_id"]
        rule = state["review_gates"]["the_clerk_has_it_reviewed"]["rule"]
        gates = state["review_gates"]["the_clerk_has_it_reviewed"]["gates"]
        for part in ("review-queue", "reads each filed request by itself", f"speckit-flow next {run}"):
            self.assertIn(part, rule)
        self.assertNotIn("agent-reviewer", rule)
        for verdict in fixture.TO_EXECUTE:
            if state["gate"]["step_id"] in gates:
                break
            result, state = project.flow("advance", run, state["occurrence_id"], verdict)
            self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(rule, state["reviewer"])

        reviewer = project.register / "reviewer"
        reads = reviewer.read_text()
        reviewer.write_text("#!/bin/sh\n")
        clerk_fixture.prepare(project.register, project.workspace, run, text=clerk_fixture.DESIGN)
        settings = {**project.env, "CLERK_FIXTURE": str(project.register)}
        waits = subprocess.Popen([clerk_fixture.BINARY, "speckit", "review", run], cwd=project.workspace, text=True,
                                 env=settings, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
        self.addCleanup(waits.kill)
        self.assertIn("Request 1 is filed", waits.stderr.readline())
        failed = clerk_fixture.file(project.register, "reviewer", "review", {"request": 1, "unfinished": "No quota."})
        self.assertEqual(failed.returncode, 0, failed.stderr)
        self.assertIn("No quota. The queue repeats it.", waits.stderr.readline())
        self.assertIsNone(waits.poll())
        reviewer.write_text(reads)
        subprocess.run([reviewer, "1"], check=True, env=settings, capture_output=True)
        printed, problem = waits.communicate(timeout=20)
        self.assertEqual(waits.returncode, 0, problem)
        self.assertEqual(json.loads(printed)["request"], 1)


if __name__ == "__main__":
    unittest.main()
