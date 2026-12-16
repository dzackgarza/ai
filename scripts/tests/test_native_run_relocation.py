from __future__ import annotations

import hashlib
import json
import shutil
import subprocess
import unittest
from pathlib import Path

from test_task_bound_commits import TaskBoundCommitTest


class NativeRunRelocationTest(TaskBoundCommitTest):
    def flow_at(self, checkout, *args):
        environment = {**self.env, "SPECIFY_INIT_DIR": str(checkout)}
        result = subprocess.run(
            ["speckit-flow", *args],
            cwd=checkout,
            env=environment,
            capture_output=True,
            text=True,
            timeout=30,
        )
        payload = (
            json.loads(result.stdout) if result.stdout.strip().startswith("{") else None
        )
        return result, payload

    def git_at(self, checkout, *args):
        return subprocess.run(
            ["git", *args],
            cwd=checkout,
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()

    def root_bytes(self, root):
        return {
            str(path.relative_to(root)): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in sorted(root.rglob("*"))
            if path.is_file()
        }

    def test_relocated_historical_red_run_publishes_once(self):
        source = self.workspace
        starting_revision = self.git("rev-parse", "HEAD")
        self.commission(
            "dzackgarza/fixture#1",
            route={
                "kind": "start",
                "workflow": "owner-sdd",
                "work_unit": "fixture:historical-relocation",
                "feature": None,
                "tasks": [],
            },
            investigation_identity="fixture:historical-relocation",
        )
        result, state = self.flow("start", "fixture:historical-relocation")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        run_id = state["run_id"]
        result, state = self.flow("advance", run_id, state["occurrence_id"], "bug")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        result, state = self.flow("next", run_id, "--holder", "ses_historicalholder001")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        reproduce_occurrence = state["occurrence_id"]
        source_run = source / ".specify/workflows/runs" / run_id
        (source_run / "request.md").write_text(
            f"Original historical request at {starting_revision}\nSource artifact: regression/historical-red.txt\n"
        )
        (source_run / "work.md").write_text(
            f"Occurrence: {reproduce_occurrence}\nOutcome: red_verified\n\nRetain the original frozen red occurrence.\n"
        )
        (source_run / "design-review-1.md").write_text("accepted\n")
        (source_run / "spec-review-1.md").write_text("aligned\n")
        (source_run / "debt.md").write_text("| D1 | retained fixture debt |\n")

        red_path = Path("regression/historical-red.txt")
        (source / red_path).parent.mkdir()
        (source / red_path).write_text("historical red payload\n")
        (source / "source-foreign.txt").write_text("leave in source\n")
        self.git("add", str(red_path), "source-foreign.txt")
        (source_run / "commit-paths.txt").write_text(f"{red_path}\n")
        (source_run / "commit-message.txt").write_text(
            "test: reproduce the historical detached checkpoint obstruction\n\nWhy: preserve the frozen red proof under its original run.\n"
        )

        target = source.parent / "canonical-main"
        subprocess.run(
            [
                "git",
                "clone",
                "-q",
                "git@github.com:dzackgarza/fixture.git",
                str(target),
            ],
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
        )
        (target / ".specify").mkdir()
        shutil.copy2(
            source / ".specify/integration.json", target / ".specify/integration.json"
        )
        (target / ".git/info/exclude").write_text(".specify/\n")
        self.git_at(target, "config", "speckit.nativeGit", "true")
        for hook in ("pre-commit", "pre-push"):
            shutil.copy2(source / ".git/hooks" / hook, target / ".git/hooks" / hook)
        (target / "foreign-staged.txt").write_text("preserve target staged work\n")
        self.git_at(target, "add", "foreign-staged.txt")
        (target / "foreign-unstaged.txt").write_text("preserve target unstaged work\n")
        foreign_staged_blob = self.git_at(target, "show", ":foreign-staged.txt")
        foreign_unstaged_bytes = (target / "foreign-unstaged.txt").read_bytes()

        self.git("switch", "--detach", "HEAD")
        blocked, detached_state = self.flow(
            "advance", run_id, reproduce_occurrence, "red_verified"
        )
        self.assertNotEqual(blocked.returncode, 0, blocked.stdout)
        self.assertEqual(detached_state["status"], "failed", detached_state)
        failed_occurrence = detached_state["current_step_id"]
        self.assertIn(
            "git-commit-reproduce", failed_occurrence.split(":"), detached_state
        )
        self.assertEqual(self.git("rev-parse", "HEAD"), starting_revision)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            starting_revision,
        )
        print(
            json.dumps(
                {
                    "detached_red_checkpoint": {
                        "returncode": blocked.returncode,
                        "status": detached_state["status"],
                        "occurrence": failed_occurrence,
                    }
                }
            )
        )

        target_run = target / ".specify/workflows/runs" / run_id
        target_run.parent.mkdir(parents=True)
        shutil.copytree(source_run, target_run)
        source_next, source_duplicate = self.flow_at(source, "next", run_id)
        target_next, target_duplicate = self.flow_at(target, "next", run_id)
        self.assertEqual(source_next.returncode, target_next.returncode)
        self.assertEqual(source_duplicate["run_id"], run_id)
        self.assertEqual(target_duplicate["run_id"], run_id)
        self.assertEqual(source_duplicate["status"], "failed")
        self.assertEqual(
            source_duplicate["current_step_id"], target_duplicate["current_step_id"]
        )
        self.assertEqual(
            {
                key: value
                for key, value in source_duplicate.items()
                if key != "resume_context"
            },
            {
                key: value
                for key, value in target_duplicate.items()
                if key != "resume_context"
            },
        )
        print(
            json.dumps(
                {
                    "duplicate_live_owners": [str(source_run), str(target_run)],
                    "occurrence": source_duplicate["current_step_id"],
                }
            )
        )

        source_before_collision = self.root_bytes(source_run)
        target_before_collision = self.root_bytes(target_run)
        collision, _ = self.flow_at(
            target,
            "relocate",
            run_id,
            "--source",
            str(source),
            "--occurrence",
            failed_occurrence,
        )
        self.assertNotEqual(collision.returncode, 0, collision.stdout)
        self.assertEqual(self.root_bytes(source_run), source_before_collision)
        self.assertEqual(self.root_bytes(target_run), target_before_collision)
        shutil.rmtree(target_run)

        before_relocation = self.root_bytes(source_run)
        relocated, receipt = self.flow_at(
            target,
            "relocate",
            run_id,
            "--source",
            str(source),
            "--occurrence",
            failed_occurrence,
        )
        self.assertEqual(relocated.returncode, 0, relocated.stdout + relocated.stderr)
        self.assertEqual(receipt["run_id"], run_id)
        self.assertEqual(receipt["source_run"], str(source_run))
        self.assertEqual(receipt["target_run"], str(target_run))
        self.assertFalse(source_run.exists())
        self.assertEqual(self.root_bytes(target_run), before_relocation)

        source_after, _ = self.flow_at(source, "next", run_id)
        self.assertNotEqual(source_after.returncode, 0, source_after.stdout)
        target_after, relocated_state = self.flow_at(target, "next", run_id)
        self.assertNotEqual(target_after.returncode, 0, target_after.stdout)
        self.assertEqual(relocated_state["run_id"], run_id)
        self.assertEqual(relocated_state["status"], detached_state["status"])
        self.assertEqual(relocated_state["current_step_id"], failed_occurrence)
        self.assertEqual(relocated_state["resume_context"]["workspace"], str(target))
        self.assertEqual(
            relocated_state["resume_context"]["run_directory"], str(target_run)
        )
        self.assertEqual(
            (target_run / "holder").read_text(), "ses_historicalholder001\n"
        )
        self.assertEqual(
            (target_run / "request.md").read_text(),
            f"Original historical request at {starting_revision}\n"
            "Source artifact: regression/historical-red.txt\n",
        )
        self.assertEqual(
            self.git_at(target, "show", ":foreign-staged.txt"), foreign_staged_blob
        )
        self.assertEqual(
            (target / "foreign-unstaged.txt").read_bytes(), foreign_unstaged_bytes
        )
        self.assertEqual(self.git("show", ":source-foreign.txt"), "leave in source")
        self.assertFalse((target / "source-foreign.txt").exists())
        self.assertEqual(
            self.git_at(target, "show", f":{red_path}"), "historical red payload"
        )

        resumed, published_state = self.flow_at(target, "resume", run_id)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        published = self.git_at(target, "rev-parse", "HEAD")
        self.assertNotEqual(published, starting_revision)
        self.assertEqual(
            self.git_at(target, "show", "-s", "--format=%P", published),
            starting_revision,
        )
        self.assertEqual(
            self.git_at(
                target,
                "diff-tree",
                "--no-commit-id",
                "--name-only",
                "-r",
                "--no-renames",
                published,
            ).splitlines(),
            [str(red_path)],
        )
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), published
        )
        self.assertIn(
            f"Spec-Kit-Run: {run_id}",
            self.git_at(target, "show", "-s", "--format=%B", published),
        )
        self.assertEqual(
            self.git_at(target, "show", ":foreign-staged.txt"), foreign_staged_blob
        )
        self.assertEqual(
            (target / "foreign-unstaged.txt").read_bytes(), foreign_unstaged_bytes
        )
        self.assertFalse(source_run.exists())
        self.assertEqual(
            published_state["resume_context"]["run_directory"], str(target_run)
        )


if __name__ == "__main__":
    unittest.main()
