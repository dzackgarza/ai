import json
import subprocess
import unittest
from pathlib import Path

from task_fixture import REPOSITORY, TO_EXECUTE, TaskFixture, task_document, with_milestone


class RefusedPushTest(TaskFixture):
    def test_milestone_push_publishes_its_units_together(self):
        feature = "specs/014-milestone"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            with_milestone(
                task_document(
                    15,
                    [
                        ("T001", " ", "lint/**", [], "Write lint/a.txt", "Read lint/a.txt"),
                        ("T002", " ", "use.txt", ["T001"], "Write use.txt", "Read use.txt"),
                    ],
                )
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan the milestone feature")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.refuse_unnormalized_lint()
        run = self.native_run(feature)
        planned = self.git("rev-parse", "HEAD")

        def land(task, name, text, verdict):
            self.commission_for_feature(feature, tasks=(task,))
            result, unit = self.flow("bind", run.name)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertEqual((unit["budget"]["milestone"], unit["budget"]["hours"]), ("v1.1", 2.0))
            (self.workspace / name).parent.mkdir(exist_ok=True)
            (self.workspace / name).write_text(text)
            path.write_text(path.read_text().replace(f"- [ ] {task}", f"- [x] {task}"))
            self.git("add", name, str(path))
            (run / "commit-paths.txt").write_text(name + "\n")
            (run / "commit-message.txt").write_text(f"Land {task}\n")
            _, state = self.flow("next", run.name)
            return self.flow("advance", run.name, state["occurrence_id"], verdict)

        def hosted():
            return self.git("--git-dir", str(self.hosted), "rev-parse", "main")

        result, state = land("T001", "lint/a.txt", "unnormalized\n", "task_done")
        self.assertEqual(result.returncode, 0, state)
        first = self.git("rev-parse", "HEAD")
        self.assertNotEqual(first, planned)
        self.assertEqual(hosted(), planned)

        def kept():
            return self.git("--git-dir", str(self.hosted), "for-each-ref", "--format=%(objectname)", "refs/heads/held-units/" + run.name)

        self.assertFalse(state["unpublished_unit"]["on_main"])
        self.assertIn(first, state["unpublished_unit"]["kept_at"])
        self.assertEqual(kept(), first)

        result, state = land("T002", "use.txt", "use\n", "executed")
        self.assertEqual(state["current_step_id"], "git-push-execute", state)
        self.assertEqual(hosted(), planned)

        (self.workspace / "lint/a.txt").write_text("normalized\n")
        self.git("add", "lint/a.txt")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, state)
        self.assertEqual(hosted(), self.git("rev-parse", "HEAD"))
        self.assertEqual(self.git("rev-parse", "HEAD^"), first)
        self.assertEqual(self.git("show", "HEAD:lint/a.txt"), "normalized")
        self.assertEqual(kept(), "")
        self.assertNotIn("unpublished_unit", state)

    def test_milestone_push_waits_in_a_run_started_on_its_issue(self):
        feature = "specs/016-issue-milestone"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        path.write_text(
            with_milestone(
                task_document(
                    16,
                    [
                        ("T001", " ", "first.txt", [], "Write first.txt", "Read first.txt"),
                        ("T002", " ", "use.txt", ["T001"], "Write use.txt", "Read use.txt"),
                    ],
                )
            )
        )
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        self.git("commit", "-qm", "Plan the milestone feature")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.commission_for_feature(feature, tasks=("T001",))
        planned = self.git("rev-parse", "HEAD")
        result, state = self.flow("start", self.issue_for_feature(feature))
        self.assertEqual(result.returncode, 0, result.stderr)
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        for verdict in TO_EXECUTE:
            result, state = self.flow(
                "advance", run.name, state["occurrence_id"], verdict
            )
        self.assertIn("names no feature directory", str(state["failure_output"]))
        result, _ = self.flow("bind", run.name, "--feature", feature)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, state)
        (self.workspace / "first.txt").write_text("first\n")
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", "first.txt", str(path))
        (run / "commit-paths.txt").write_text("first.txt\n")
        (run / "commit-message.txt").write_text("Land T001\n")
        _, state = self.flow("next", run.name)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "task_done")
        self.assertEqual(result.returncode, 0, state)
        self.assertNotEqual(self.git("rev-parse", "HEAD"), planned)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), planned
        )

    def refuse_unnormalized_lint(self):
        hook = self.workspace / ".git/hooks/pre-push"
        hook.rename(hook.with_name("pre-push-stage"))
        hook.write_text(
            '#!/bin/sh\n'
            'git show HEAD:lint/a.txt 2>/dev/null | grep -q unnormalized && exit 1\n'
            'exec "$0-stage" "$@"\n'
        )
        hook.chmod(0o755)

    def advance_remote(self, path="remote.txt", text="another checkout\n"):
        upstream = Path(self.workspace.parent / "upstream")
        subprocess.run(
            ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", str(upstream)],
            env=self.env,
            check=True,
        )
        (upstream / path).write_text(text)
        for command in (
            ["add", path],
            ["-c", "core.hooksPath=/dev/null", "commit", "-q", "-m", "Move the remote"],
            ["-c", "core.hooksPath=/dev/null", "push", "-q", "origin", "main"],
        ):
            subprocess.run(["git", *command], cwd=upstream, env=self.env, check=True)

    def refused_lint_unit(
        self,
        remote_moves=False,
        correction="normalized\n",
        base=None,
        unit_text="unnormalized\n",
        assigned=False,
    ):
        feature = "specs/013-push-correction"
        path = self.workspace / feature / "tasks.md"
        path.parent.mkdir()
        rows = [("T001", " ", "lint/**", [], "Write lint/a.txt", "Read lint/a.txt")]
        if assigned:
            rows.append(("T002", " ", "later/**", ["T001"], "Write later/b.txt", "Read later/b.txt"))
        path.write_text(task_document(14, rows))
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("add", str(path))
        lint = self.workspace / "lint/a.txt"
        lint.parent.mkdir()
        if base is not None:
            lint.write_text(base)
            self.git("add", "lint/a.txt")
        self.git("commit", "-qm", "Plan the push-correction feature")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")
        self.refuse_unnormalized_lint()
        exact = {"work_unit": f"{feature}:T001", "feature_directory": feature, "task_ids": "T001"}
        run = self.native_run(feature, **(exact if assigned else {}))
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        lint.write_text(unit_text)
        self.git("add", "lint/a.txt")
        path.write_text(path.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", str(path))
        (run / "commit-paths.txt").write_text("lint/a.txt\n")
        (run / "commit-message.txt").write_text("Land T001 in the push-correction feature\n")
        if remote_moves:
            self.advance_remote(*(("lint/a.txt", remote_moves) if isinstance(remote_moves, str) else ()))
        result, state = self.flow("next", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        result, state = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertNotEqual(result.returncode, 0, state)
        self.assertEqual(state["current_step_id"], "git-push-execute", state)
        unit = json.loads((run / "units.jsonl").read_text())["sha"]
        lint.write_text(correction)
        self.git("add", "lint/a.txt")
        return run, unit

    def assert_replaced_unit(self, run, unit, replacement):
        self.assertEqual(self.git("show", f"{replacement}:lint/a.txt"), "normalized")
        self.assertEqual(
            self.git("rev-parse", f"{replacement}^"), self.git("rev-parse", f"{unit}^")
        )
        self.assertNotEqual(
            subprocess.run(
                ["git", "merge-base", "--is-ancestor", unit, "origin/main"],
                cwd=self.workspace,
                env=self.env,
            ).returncode,
            0,
        )
        trailers = self.git("show", "-s", "--format=%(trailers:only)", replacement)
        self.assertIn(f"Spec-Kit-Run: {run.name}\n", trailers + "\n")

    def test_push_check_correction_reaches_the_published_unit(self):
        run, unit = self.refused_lint_unit()
        (self.workspace / "other.txt").write_text("another agent\n")
        self.git("add", "other.txt")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        self.assert_replaced_unit(run, unit, published)
        trailers = self.git("show", "-s", "--format=%(trailers:only)", published)
        self.assertIn("Spec-Kit-Tasks: T001\n", trailers + "\n")
        rows = [
            json.loads(line)
            for line in (run / "units.jsonl").read_text().splitlines()
            if line.strip()
        ]
        self.assertEqual(
            [(row["tasks"], row["sha"]) for row in rows], [(["T001"], published)]
        )
        self.assertEqual(self.git("diff", "--cached", "--name-only"), "other.txt")

    def test_push_of_a_landed_unit_needs_a_commission_that_names_its_tasks(self):
        run, unit = self.refused_lint_unit()
        feature = "specs/013-push-correction"
        before = self.git("ls-remote", "origin", "refs/heads/main")
        self.commission_for_feature(feature, tasks=("T002",))
        result, state = self.flow("resume", run.name)
        self.assertNotEqual(result.returncode, 0, state)
        guarded = json.loads((run / "state.json").read_text())["step_results"]
        refusal = json.dumps(guarded["git-push-execute"]) + result.stderr
        self.assertIn(
            "Refused native Git checkpoint git-push-execute", refusal
        )
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/main"), before)
        self.commission_for_feature(feature, tasks=("T001",))
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.assert_replaced_unit(run, unit, self.git("rev-parse", "HEAD"))

    def test_push_check_correction_of_an_exact_task_assignment(self):
        run, unit = self.refused_lint_unit(assigned=True)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        self.assert_replaced_unit(run, unit, published)
        self.assertNotEqual(state["current_step_id"], "git-push-execute", state)

    def test_push_check_correction_after_the_remote_moved(self):
        run, unit = self.refused_lint_unit(remote_moves=True)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        replacement = self.git("rev-parse", f"{published}^1")
        self.assert_replaced_unit(run, unit, replacement)
        self.assertEqual(self.git("show", f"{published}:remote.txt"), "another checkout")
        self.assertEqual(self.git("show", f"{published}:lint/a.txt"), "normalized")
        self.assertNotEqual(
            subprocess.run(
                ["git", "cat-file", "-e", f"{replacement}:remote.txt"],
                cwd=self.workspace,
                env=self.env,
            ).returncode,
            0,
        )

    def test_push_check_correction_keeps_incoming_changes_of_the_path_out_of_the_unit(self):
        base = "one\ntwo\nthree\nfour\nfive\n"
        run, unit = self.refused_lint_unit(
            remote_moves="one\ntwo\nthree\nfour\nFIVE\n",
            base=base,
            unit_text="unnormalized\ntwo\nthree\nfour\nfive\n",
            correction="normalized\ntwo\nthree\nfour\nFIVE\n",
        )
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        replacement = self.git("rev-parse", f"{published}^1")
        self.assertEqual(
            self.git("show", f"{replacement}:lint/a.txt"), "normalized\ntwo\nthree\nfour\nfive"
        )
        self.assertEqual(
            self.git("show", f"{published}:lint/a.txt"), "normalized\ntwo\nthree\nfour\nFIVE"
        )
        self.assertEqual(
            self.git("rev-parse", f"{replacement}^"), self.git("rev-parse", f"{unit}^")
        )

    def test_raw_commit_at_a_failed_push_step_is_refused(self):
        run, unit = self.refused_lint_unit()
        commit = subprocess.run(
            ["git", "commit", "-qm", "Correct the lint file"],
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
        )
        self.assertNotEqual(commit.returncode, 0, commit.stdout)
        self.assertEqual(self.git("rev-parse", "HEAD"), unit)

    def test_push_check_correction_repeats_on_the_replacement(self):
        run, unit = self.refused_lint_unit(correction="still unnormalized\n")
        result, state = self.flow("resume", run.name)
        self.assertNotEqual(result.returncode, 0, state)
        self.assertEqual(state["current_step_id"], "git-push-execute", state)
        (self.workspace / "lint/a.txt").write_text("normalized\n")
        self.git("add", "lint/a.txt")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        self.assert_replaced_unit(run, unit, published)
        rows = [
            json.loads(line)
            for line in (run / "units.jsonl").read_text().splitlines()
            if line.strip()
        ]
        self.assertEqual(
            [(row["tasks"], row["sha"]) for row in rows], [(["T001"], published)]
        )

    def test_push_check_correction_is_attributed_to_the_replacement(self):
        run, unit = self.refused_lint_unit()
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        flow = REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow"
        attributed = subprocess.run(
            [str(flow), "install", "attributable", str(self.workspace), run.name, published],
            capture_output=True, text=True,
        )
        self.assertEqual(attributed.returncode, 0, attributed.stderr)
        changes = json.loads(attributed.stdout)
        self.assertEqual(
            changes["lint/a.txt"], [[self.git("rev-parse", f"{unit}^"), published]]
        )

    def test_push_check_correction_follows_a_commit_above_the_unit(self):
        run, unit = self.refused_lint_unit()
        (self.workspace / "notes.txt").write_text("another agent\n")
        self.git("add", "notes.txt")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-qm", "Another agent's note", "--", "notes.txt")
        self.env.pop("SPECKIT_TRIVIAL")
        above = self.git("rev-parse", "HEAD")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        published = self.git("rev-parse", "origin/main")
        self.assertEqual(
            self.git("log", "--format=%H", f"{unit}^..{published}").splitlines(), [published, above, unit]
        )
        message = self.git("show", "-s", "--format=%B", published)
        self.assertIn(unit, message)
        self.assertIn(f"Spec-Kit-Run: {run.name}", message)

    def stop_replacement_at(self, hook):
        """Kill the push step once, from a Git hook that runs while the unit commit is being replaced."""
        path = self.workspace / ".git/hooks" / hook
        earlier = path.read_text().split("\n", 1)[1] if path.exists() else ""
        path.write_text(
            "#!/bin/sh\n"
            "if [ -f .git/stop-once ]; then rm .git/stop-once; "
            "kill -9 $(ps -o ppid= -p $PPID); exit 1; fi\n" + earlier
        )
        path.chmod(0o755)
        (self.workspace / ".git/stop-once").touch()

    def assert_stopped_replacement_finishes(self, hook):
        run, unit = self.refused_lint_unit()
        self.stop_replacement_at(hook)
        result, state = self.flow("resume", run.name)
        self.assertNotEqual(result.returncode, 0, state)
        self.assertFalse((self.workspace / ".git/stop-once").exists(), result.stderr)
        self.assertNotEqual(self.git("rev-parse", "HEAD"), unit)
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        self.assert_replaced_unit(run, unit, self.git("rev-parse", "origin/main"))

    def test_push_step_that_stopped_before_its_replacement_commit_finishes_on_resume(self):
        self.assert_stopped_replacement_finishes("pre-commit")

    def test_push_step_that_stopped_after_its_replacement_commit_finishes_on_resume(self):
        self.assert_stopped_replacement_finishes("post-commit")

    def test_push_check_correction_on_a_route_without_task_list(self):
        self.refuse_unnormalized_lint()
        state = self.to_execute("fixture push correction", ("source",))
        run = self.workspace / ".specify/workflows/runs" / state["run_id"]
        lint = self.workspace / "lint/a.txt"
        lint.parent.mkdir()
        lint.write_text("unnormalized\n")
        self.git("add", "lint/a.txt")
        (run / "commit-message.txt").write_text("Write the lint file\n")
        result, state = self.flow("advance", state["run_id"], state["occurrence_id"], "executed")
        self.assertNotEqual(result.returncode, 0, state)
        unit = self.git("rev-parse", "HEAD")
        lint.write_text("normalized\n")
        self.git("add", "lint/a.txt")
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, state))
        self.git("fetch", "-q", "origin")
        self.assert_replaced_unit(run, unit, self.git("rev-parse", "origin/main"))

    def commit_step_that_stopped(self, *, budget=None):
        feature = "specs/025-stopped-commit"
        tasks = self.plan_unscoped_feature(
            feature, [("T001", " ", "first/**", [], "Write first/a.txt", "Read first/a.txt")],
            budget=budget,
        )
        run = self.native_run(
            feature, work_unit=f"{feature}:T001", feature_directory=feature, task_ids="T001"
        )
        result, _ = self.flow("bind", run.name)
        self.assertEqual(result.returncode, 0, result.stderr)
        binding = json.loads((run / "binding.json").read_text())
        if budget:
            binding["budget"]["bound_at"] -= 3600
            binding["budget"]["earlier_hours"] = 0.5
            (run / "binding.json").write_text(json.dumps(binding) + "\n")
        (self.workspace / "first").mkdir()
        (self.workspace / "first/a.txt").write_text("T001\n")
        self.git("add", "first/a.txt")
        tasks.write_text(tasks.read_text().replace("- [ ] T001", "- [x] T001"))
        self.git("add", str(tasks))
        (run / "commit-message.txt").write_text("T001 Write first/a.txt\n")
        (run / "commit-paths.txt").write_text("first/a.txt\n")
        (run / "units.jsonl").mkdir()
        _, state = self.flow("next", run.name)
        result, stopped = self.flow("advance", run.name, state["occurrence_id"], "executed")
        self.assertEqual(result.returncode, 1, stopped)
        self.assertIn("git-commit-execute", stopped["current_step_id"].split(":"))
        (run / "units.jsonl").rmdir()
        self.assertTrue((run / "binding.json").exists())
        landed = self.git("rev-parse", "HEAD")
        self.assertNotEqual(landed, binding["base_sha"])
        return run, binding, landed

    def assert_commit_step_finished(self, run, landed):
        result, state = self.flow("resume", run.name)
        self.assertEqual(result.returncode, 0, (result.stderr, self.step_error(run)))
        self.assertEqual(self.git("rev-parse", "HEAD"), landed)
        rows = map(json.loads, (run / "units.jsonl").read_text().splitlines())
        self.assertEqual([row["sha"] for row in rows], [landed])
        for name in ("binding.json", "commit-paths.txt", "commit-message.txt"):
            self.assertFalse((run / name).exists(), name)

    def test_landed_unit_carries_its_hours(self):
        run, binding, landed = self.commit_step_that_stopped(budget="2h")
        lines = self.git("show", "-s", "--format=%B", landed).splitlines()
        self.assertEqual(lines[lines.index("Spec-Kit-Tasks: T001") + 1],
                         "Spec-Kit-Budget: v1.1 1.5h/2h")
        self.assertFalse((run / "units.jsonl").exists())
        binding["budget"]["bound_at"] -= 3600
        (run / "binding.json").write_text(json.dumps(binding) + "\n")
        self.assert_commit_step_finished(run, landed)
        row = json.loads((run / "units.jsonl").read_text())
        self.assertEqual((row["milestone"], row["used_hours"], row["budget_hours"]),
                         ("v1.1", 1.5, 2))

    def test_a_commit_step_that_stopped_before_its_record_finishes_on_resume(self):
        run, _, landed = self.commit_step_that_stopped()
        self.assert_commit_step_finished(run, landed)

    def test_a_commit_step_that_stopped_after_its_unbinding_finishes_on_resume(self):
        run, binding, landed = self.commit_step_that_stopped()
        row = {"unit": binding["unit"], "tasks": binding["tasks"], "sha": landed}
        (run / "units.jsonl").write_text(json.dumps({**row, "completed_commits": 0}) + "\n")
        (run / "binding.json").unlink()
        self.assert_commit_step_finished(run, landed)


if __name__ == "__main__":
    unittest.main()
