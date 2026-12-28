"""What an agent claims at a gate is compared with the repository by the step after the gate."""

import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

import yaml

FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
RUN = "0a1b2c3d"
FEATURE = "specs/001-fixture"


class ObservedClaimsTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="observed-claims-")
        self.addCleanup(temp.cleanup)
        self.work = Path(temp.name) / "work"
        self.hosted = Path(temp.name) / "hosted.git"
        subprocess.run(["git", "init", "-q", "-b", "main", str(self.work)], check=True)
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True)
        transport = Path(temp.name) / "transport"
        transport.write_text(
            "#!/bin/sh\ncase \"$*\" in\n"
            f"*git-receive-pack*) exec git-receive-pack '{self.hosted}';;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.env = {
            **os.environ,
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_SSH_COMMAND": str(transport),
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
            "SPECKIT_GIT_RUN": RUN,
        }
        for name in ("GIT_CONFIG_COUNT", "GIT_INDEX_FILE", "SPECKIT_GIT_STEP"):
            self.env.pop(name, None)
        self.git("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        (self.work / ".git/info/exclude").write_text(".specify/\n")
        self.spec = self.work / FEATURE / "spec.md"
        self.spec.parent.mkdir(parents=True)
        (self.work / FEATURE / "tasks.md").write_text(
            "# Work unit [#7](https://github.com/dzackgarza/fixture/issues/7)\n"
        )
        self.git("add", "specs")
        self.git("commit", "-qm", "Plan the feature")
        self.git("push", "-q", "origin", "main")
        self.started(FEATURE)

    def git(self, *args):
        subprocess.run(["git", *args], cwd=self.work, env=self.env, check=True)

    def started(self, unit):
        run = self.work / ".specify/workflows/runs" / RUN
        run.mkdir(parents=True, exist_ok=True)
        state = {"run_id": RUN, "workflow_id": "owner-sdd", "inputs": {"work_unit": unit}}
        (run / "state.json").write_text(json.dumps(state))

    def observe(self, *what):
        return subprocess.run(
            [str(FLOW), "observe", *what], cwd=self.work, env=self.env,
            capture_output=True, text=True, timeout=30,
        )

    def test_a_retained_specification_is_at_head_and_unchanged(self):
        self.assertIn("is not at HEAD", self.observe("retained", "spec").stderr)
        self.spec.write_text("# The specification\n")
        self.assertEqual(self.observe("retained", "spec").returncode, 1)
        self.git("add", "specs")
        self.git("commit", "-qm", "Specify the feature")
        for unit in (FEATURE, "dzackgarza/fixture#7"):
            self.started(unit)
            seen = self.observe("retained", "spec")
            self.assertEqual(seen.returncode, 0, seen.stderr)
            self.assertEqual(list(json.loads(seen.stdout)["retained"]), [f"{FEATURE}/spec.md"])
        self.assertEqual(self.observe("retained", "plan").returncode, 1)
        self.spec.write_text("# Another specification\n")
        self.assertIn("differs from the version at HEAD", self.observe("retained", "spec").stderr)

    def test_a_run_without_a_feature_retains_nothing(self):
        self.started("dzackgarza/fixture#8")
        self.assertIn("names no feature directory", self.observe("retained", "spec").stderr)

    def test_a_delivery_is_on_the_remote_branch(self):
        seen = self.observe("published")
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.spec.write_text("# The specification\n")
        self.git("add", "specs")
        self.assertIn("uncommitted changes", self.observe("published").stderr)
        self.git("commit", "-qm", "Specify the feature")
        self.assertIn("not on main of the remote", self.observe("published").stderr)
        self.git("push", "-q", "origin", "main")
        self.assertEqual(self.observe("published").returncode, 0)

    def bind(self, acceptance):
        (self.work / FEATURE / "tasks.md").write_text(
            "# Work unit [#7](https://github.com/dzackgarza/fixture/issues/7)\n"
            "### Unit 1: T001, T002\nPaths: made.txt\n"
            f"- [ ] T001 id = \"T001\"\n    acceptance = {json.dumps(acceptance)}\n"
            "- [ ] T002 id = \"T002\"\n    acceptance = \"A reader finds the file.\"\n"
        )
        self.git("commit", "-qam", "Plan the unit")
        run = self.work / ".specify/workflows/runs" / RUN
        binding = {"unit": "1", "tasks": ["T001", "T002"], "feature": FEATURE, "base_sha": "HEAD"}
        (run / "binding.json").write_text(json.dumps(binding))

    def bound(self, acceptance):
        self.bind(acceptance)
        return self.observe("accepted")

    def test_the_acceptance_of_the_plan_is_carried_out(self):
        plan = (
            "```console\n$ name=made.txt\n$ cat $name\none ... end\n...\nthree <n> of <n>\n"
            "$ grep -c four $name\n0\n```\nAnd by hand."
        )
        self.assertIn("these lines:\none ... end", self.bound(plan).stderr)
        (self.work / "made.txt").write_text("one to end\ntwo\nthree 3 of 4.5\n")
        seen = self.observe("accepted")
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(
            json.loads(seen.stdout)["accepted"],
            {"T001": ["name=made.txt", "cat $name", "grep -c four $name"], "T002": []},
        )
        for refused in ("three 3 of 4.5\none to end\n", "one to end\nthree 3 of <n>\n", "one to end\nthree  of 3\n"):
            (self.work / "made.txt").write_text(refused)
            self.assertEqual(self.observe("accepted").returncode, 1, refused)

    def test_acceptance_runs_the_here_document_before_matching_its_output(self):
        command = (
            "PYTHONPATH=scripts python3 - <<'PY'\n"
            "from pathlib import Path\n\n"
            "assert Path('value').read_text() == 'right'\n"
            "print('accepted')\nPY"
        )
        plan = f"```console\n$ {command}\naccepted\n$ cat value\nright\n```"
        (self.work / "value").write_text("right")
        seen = self.bound(plan)
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(json.loads(seen.stdout)["accepted"]["T001"], [command, "cat value"])
        (self.work / "value").write_text("wrong")
        failed = self.observe("accepted")
        self.assertEqual(failed.returncode, 1, failed.stderr)
        self.assertIn("AssertionError", failed.stderr)
        self.assertIn("these lines:\naccepted", failed.stderr)

    def test_a_prompt_inside_a_here_document_is_data_and_the_end_is_required(self):
        command = 'cat <<"END"\n$ touch unwanted\nEND'
        seen = self.bound(f"```console\n$ {command}\n...\n```")
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(json.loads(seen.stdout)["accepted"]["T001"], [command])
        self.assertFalse((self.work / "unwanted").exists())
        broken = self.bound("```console\n$ cat <<END\n$ true\n```")
        self.assertEqual(broken.returncode, 1, broken.stderr)
        self.assertIn("no closing END line", broken.stderr)

    def test_a_continued_loop_is_one_command_with_its_own_expected_output(self):
        command = "for case in one two \\\n    three four; do\n    echo \"$case\"; done"
        plan = "```console\n$ " + command + "\none\ntwo\nthree\nfour\n$ echo $case\nfour\n```"
        seen = self.bound(plan)
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(json.loads(seen.stdout)["accepted"]["T001"], [command, "echo $case"])
        failed = self.bound(plan.replace("\nthree\n", "\nmissing\n"))
        self.assertEqual(failed.returncode, 1, failed.stderr)
        self.assertIn("missing", failed.stderr)

    def test_a_command_without_shown_lines_must_succeed(self):
        self.assertEqual(self.bound("```console\n$ true\n```").returncode, 0)
        self.assertEqual(self.bound("```console\n$ echo a\n...\n```").returncode, 0)
        for failing in ("$ false", "$ false\n...", "$ exit 3\n$ true"):
            seen = self.bound(f"```console\n{failing}\n```")
            self.assertEqual(seen.returncode, 1, failing)
        self.assertIn("must succeed", seen.stderr)

    def regression(self, chosen):
        run = self.work / ".specify/workflows/runs" / RUN
        state = json.loads((run / "state.json").read_text())
        state["step_results"] = {step: {"output": {"choice": choice}} for step, choice in chosen.items()}
        (run / "state.json").write_text(json.dumps(state))
        return run / "commit-message.txt"

    def test_the_failing_test_of_a_defect_is_run_before_the_correction(self):
        message = self.regression({"reproduce": "red_verified"})
        self.assertIn("No commit names the failing test", self.observe("reproduced").stderr)
        cases = {"grep -q green made.txt": 0, "true": 1, "absent-program": 1, "timeout 0.1 sleep 5": 1}
        for command, status in cases.items():
            message.write_text(f"Show the defect\n\nRegression: {command}\n")
            seen = self.observe("reproduced")
            self.assertEqual(seen.returncode, status, command + seen.stderr)
        self.assertIn("exit status 124", seen.stderr)

    def test_the_test_of_a_repaired_defect_succeeds(self):
        self.git("commit", "-q", "--allow-empty", "-m", "Another defect\n\nRegression: true")
        message = self.regression({"reproduce": "already_fixed"})
        self.assertIn("No command shows", self.observe("repaired").stderr)
        for command, status in {"false": 1, "absent-program": 1, "test -d specs": 0}.items():
            message.write_text(f"Regression: {command}\n")
            seen = self.observe("repaired")
            self.assertEqual(seen.returncode, status, command + seen.stderr)

    def test_the_test_that_showed_the_defect_succeeds_at_the_end(self):
        self.git("commit", "-q", "--allow-empty", "-m", "Show the defect\n\nRegression: grep -q green made.txt")
        self.assertEqual(self.observe("reproduced").returncode, 0)
        red = {"reproduce": "red_verified"}
        self.regression({**red, "execute": "executed"})
        self.assertIn("must succeed now", self.observe("accepted").stderr)
        self.regression({**red, "execute": "task_done"})
        self.assertEqual(self.observe("accepted").returncode, 0)
        (self.work / "made.txt").write_text("green\n")
        self.regression({**red, "execute": "executed"})
        seen = self.observe("accepted")
        self.assertEqual(json.loads(seen.stdout)["corrected"]["command"], "grep -q green made.txt", seen.stderr)

    def plan_feature(self):
        record = self.work / ".specify/workflows/runs" / RUN / "state.json"
        state = json.loads(record.read_text())
        state["step_results"] = {"intake": {"output": {"choice": "feature"}}}
        record.write_text(json.dumps(state))

    def test_a_plan_whose_acceptance_reads_the_commit_is_refused(self):
        self.plan_feature()
        self.bound("```console\n$ git show :made.txt\n```\nHEAD moves.")
        self.assertEqual(self.observe("planned").returncode, 0, self.observe("planned").stderr)
        self.bound("```console\n$ git diff --stat HEAD~1\n```")
        self.assertIn("git diff --stat HEAD~1", self.observe("planned").stderr)

    def test_planning_distinguishes_a_temporary_git_revision_from_the_unit(self):
        self.plan_feature()
        fixture = '''```console
$ python3 - <<'PY'
from pathlib import Path
import subprocess, tempfile
with tempfile.TemporaryDirectory() as tmp:
    repo = Path(tmp) / "peer"
    cmd = ["git", "-C", str(repo), "-c", "user.name=test", "-c", "user.email=t@example.org"]
    repo.mkdir()
    for args in (["init", "-q"], ["commit", "-q", "--allow-empty", "-m", "peer"]):
        subprocess.run([*cmd, *args], check=True)
    oid = subprocess.run([*cmd, "rev-parse", "HEAD"], check=True, capture_output=True, text=True).stdout
    assert oid.strip()
PY
```'''
        ran = self.bound(fixture)
        self.assertEqual(ran.returncode, 0, ran.stderr)
        plan = self.observe("planned")
        self.assertEqual(plan.returncode, 0, plan.stderr)
        for unsafe in (
            fixture.replace('Path(tmp) / "peer"', 'Path(".")'),
            fixture.replace('Path(tmp) / "peer"', 'Path(tmp) / ".."'),
            fixture.replace('    repo =', '    tmp = "."\n    repo ='),
            fixture.replace('str(repo)', '"."'),
            fixture.replace('str(repo)', 'str(repo), "-C", "/project"'),
            fixture.replace('    oid =', '    cmd = ["git"]\n    oid ='),
            fixture.replace('    assert oid.strip()', '    subprocess.run(["git", "show", "HEAD:made.txt"])'),
            fixture.replace('    assert oid.strip()', '    subprocess.run(["git", "-C", ".", "rev-parse", "HEAD"])'),
        ):
            with self.subTest(unsafe=unsafe):
                self.bind(unsafe)
                self.assertIn("read HEAD", self.observe("planned").stderr)

    def test_a_split_task_continues_only_on_the_published_split_of_a_finished_decomposition(self):
        runs = self.work / ".specify/workflows/runs"
        child = runs / "4e5f6a7b/state.json"
        child.parent.mkdir(parents=True)
        self.assertIn("has taken no decomposition run", self.observe("decomposed").stderr)
        record = runs / RUN / "state.json"
        state = json.loads(record.read_text())
        state["inputs"]["decompositions"] = "4e5f6a7b"
        record.write_text(json.dumps(state))
        head = subprocess.run(
            ["git", "rev-parse", "HEAD"], cwd=self.work, env=self.env,
            check=True, capture_output=True, text=True,
        ).stdout.strip()

        def finished(status="completed", parent=RUN, choice="decomposed", replaced=("T003",), commit=head):
            child.write_text(json.dumps({
                "run_id": "4e5f6a7b", "workflow_id": "decompose", "status": status,
                "inputs": {"parent_run": parent},
                "step_results": {
                    "plan-decomposition": {"output": {"choice": choice}},
                    "git-commit-write-tasks": {
                        "output": {"data": {"replacements": list(replaced), "commit": commit}}
                    },
                },
            }))
            return self.observe("decomposed")

        seen = finished()
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(json.loads(seen.stdout), {"decomposed": "4e5f6a7b"})
        for refused in (
            {"status": "paused"}, {"parent": "99999999"}, {"choice": "planning_flaw"}, {"replaced": ()},
        ):
            self.assertIn("is not a completed decomposition", finished(**refused).stderr, refused)
        self.assertIn("are not in HEAD", finished(commit="0" * 40).stderr)

    def test_a_run_has_finished_when_no_open_task_of_its_work_is_left(self):
        self.assertIsNone(json.loads(self.observe("finished").stdout)["finished"])
        tasks = self.work / FEATURE / "tasks.md"
        self.bound("A reader finds the file.")
        run = self.work / ".specify/workflows/runs" / RUN

        def finished(stated="", left=("T003",)):
            tasks.write_text(
                "# Work unit [#7](https://github.com/dzackgarza/fixture/issues/7)\n- [x] T000 done\n"
                + "".join(f"- [ ] {task} open\n" for task in ("T001", *left))
            )
            self.git("commit", "-q", "--allow-empty", "-am", "Plan")
            state = json.loads((run / "state.json").read_text())
            state["inputs"]["task_ids"] = stated
            state["step_results"] = {"intake": {"output": {"choice": "feature"}}}
            (run / "state.json").write_text(json.dumps(state))
            (run / "binding.json").write_text(json.dumps({"tasks": ["T001"], "feature": FEATURE}))
            return self.observe("finished")

        self.assertIn("open tasks T003.", finished().stderr)
        self.assertEqual(finished(left=()).returncode, 0)
        self.assertEqual(finished(stated="T001").returncode, 0)
        self.assertEqual(finished(stated="T001,T003").returncode, 1)


    def test_a_run_closes_only_when_its_record_shows_each_guarantee(self):
        definition = yaml.safe_load((FLOW.parents[4] / "decompose.yml").read_text())
        last = definition["steps"][-1]
        self.assertEqual(last["id"], "conclusion")
        self.env["GUARANTEES"] = last["env"]["GUARANTEES"]
        steps = ["decomposition-loop:plan-decomposition:1", "decomposition-loop:review-decomposition:1"]
        accepted = {"plan-decomposition": "decomposed", "review-decomposition": "accepted", "write-tasks": "written"}
        self.recorded(accepted, [*steps, "write-tasks"])
        seen = self.observe("conclusion")
        self.assertEqual(seen.returncode, 0, seen.stderr)
        self.assertEqual(json.loads(seen.stdout)["concluded"], 2)
        for answers, order in (
            ({**accepted, "review-decomposition": "revise"}, [*steps, "write-tasks"]),
            (accepted, [*reversed(steps), "write-tasks"]),
            (accepted, ["write-tasks", *steps]),
            (accepted, steps),
        ):
            self.recorded(answers, order)
            seen = self.observe("conclusion")
            self.assertEqual(seen.returncode, 1)
            self.assertIn("does not show what its workflow guarantees", seen.stderr)

    def recorded(self, answers, order):
        run = self.work / ".specify/workflows/runs" / RUN
        results = {step: {"output": {"choice": answer}} for step, answer in answers.items()}
        (run / "state.json").write_text(json.dumps({"workflow_id": "decompose", "step_results": results}))
        events = [{"event": "step_completed", "step_id": step, "status": "completed"} for step in order]
        events.append({"event": "step_completed", "step_id": "plan-decomposition", "status": "paused"})
        (run / "log.jsonl").write_text("".join(json.dumps(event) + "\n" for event in events))

if __name__ == "__main__":
    unittest.main()
