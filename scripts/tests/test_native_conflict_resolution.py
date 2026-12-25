from __future__ import annotations

import json
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_task_bound_commits import TO_EXECUTE, HELPER, TaskBoundCommitTest

BASE_MACROS = """{
  "macros": {
    "alpha": "base-alpha",
    "shared": "base-shared",
    "omega": "base-omega"
  }
}
"""
LOCAL_MACROS = """{
  "macros": {
    "alpha": "local-alpha",
    "shared": "local-shared",
    "omega": "base-omega"
  }
}
"""
MOVED_MACROS = LOCAL_MACROS.replace("local-shared", "moved-shared")
REMOTE_MACROS = """{
  "macros": {
    "alpha": "base-alpha",
    "shared": "remote-shared",
    "omega": "remote-omega"
  }
}
"""
RESOLVED_MACROS = """{
  "macros": {
    "alpha": "local-alpha",
    "shared": "local-shared + remote-shared",
    "omega": "remote-omega"
  }
}
"""
BASE_EMIT = 'LOCAL = "base-local"\nSEPARATOR = "unchanged"\nREMOTE = "base-remote"\n'
LOCAL_EMIT = 'LOCAL = "local-edit"\nSEPARATOR = "unchanged"\nREMOTE = "base-remote"\n'
REMOTE_EMIT = 'LOCAL = "base-local"\nSEPARATOR = "unchanged"\nREMOTE = "remote-edit"\n'
MERGED_EMIT = 'LOCAL = "local-edit"\nSEPARATOR = "unchanged"\nREMOTE = "remote-edit"\n'
RACE_LOCAL_EMIT = 'LOCAL = "local-edit"\nSEPARATOR = "local"\nREMOTE = "base-remote"\n'
RACE_REMOTE_EMIT = (
    'LOCAL = "base-local"\nSEPARATOR = "remote"\nREMOTE = "remote-edit"\n'
)
RACE_RESOLVED_EMIT = (
    'LOCAL = "local-edit"\nSEPARATOR = "local + remote"\nREMOTE = "remote-edit"\n'
)


class NativeConflictResolutionTest(TaskBoundCommitTest):
    def test_staged_resolution_resumes_native_push(self) -> None:
        macro_path = self.workspace / "vocabularies/macros.json"
        emit_path = self.workspace / "tools/qualc/emit.py"
        macro_path.parent.mkdir()
        emit_path.parent.mkdir(parents=True)
        macro_path.write_text(BASE_MACROS)
        emit_path.write_text(BASE_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-q", "-m", "Create the merge fixture baseline")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")

        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, binding = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])

        with tempfile.TemporaryDirectory(prefix="native-conflict-peer-") as peer:
            subprocess.run(
                ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", peer],
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "config", "core.hooksPath", ".git/hooks"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            peer_macro = Path(peer) / "vocabularies/macros.json"
            peer_emit = Path(peer) / "tools/qualc/emit.py"
            peer_macro.write_text(REMOTE_MACROS)
            peer_emit.write_text(REMOTE_EMIT)
            subprocess.run(
                ["git", "add", "vocabularies/macros.json", "tools/qualc/emit.py"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "commit", "-q", "-m", "Advance the remote fixture"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "push", "-q", "origin", "main"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            remote_candidate = subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=peer, env=self.env, text=True
            ).strip()

        macro_path.write_text(LOCAL_MACROS)
        emit_path.write_text(LOCAL_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        tasks_path = self.workspace / "specs/001-fixture/tasks.md"
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "specs/001-fixture/tasks.md")
        (run / "commit-message.txt").write_text("Implement the local merge candidate\n")
        (run / "commit-paths.txt").write_text(
            "vocabularies/macros.json\ntools/qualc/emit.py\n"
        )

        conflicted, failed = self.flow(
            "advance", run_id, state["occurrence_id"], "executed"
        )
        self.assertEqual(
            conflicted.returncode, 1, conflicted.stdout + conflicted.stderr
        )
        self.assertEqual(failed["current_step_id"], "git-push-execute")
        local_candidate = self.git("rev-parse", "HEAD")
        self.assertNotEqual(local_candidate, remote_candidate)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            remote_candidate,
        )

        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        foreign = self.workspace / "foreign.txt"
        foreign.write_text("not part of the conflict resolution\n")
        self.git("add", "foreign.txt")
        self.assertEqual(
            set(self.git("diff", "--cached", "--name-only", "HEAD").splitlines()),
            {"foreign.txt", "vocabularies/macros.json"},
        )

        refused, _ = self.flow("resume", run_id)
        self.assertEqual(refused.returncode, 1)
        self.assertEqual(self.git("rev-parse", "HEAD"), local_candidate)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            remote_candidate,
        )
        self.git("rm", "-q", "--cached", "foreign.txt")

        qc_parents = self.workspace.parent / "native-pre-push-parents"
        qc_macros = self.workspace.parent / "native-pre-push-macros.json"
        hook = self.workspace / ".git/hooks/pre-push"
        hook.write_text(
            "#!/bin/sh\n"
            'refs=$(mktemp)\ncat > "$refs"\n'
            f'python3 \'{HELPER}\' guard-push "$2" "$refs" || exit $?\n'
            f"git show -s --format=%H%x20%P HEAD >> '{qc_parents}'\n"
            f"git show HEAD:vocabularies/macros.json > '{qc_macros}'\n"
        )
        hook.chmod(0o755)

        resumed, published = self.flow("resume", run_id)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        self.assertIn("converge", published["gate"]["step_id"].split(":"))
        merge = self.git("rev-parse", "HEAD")
        self.assertEqual(
            self.git("show", "-s", "--format=%P", merge),
            f"{local_candidate} {remote_candidate}",
        )
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), merge)
        self.assertEqual(
            self.git("show", f"{merge}:vocabularies/macros.json"),
            RESOLVED_MACROS.strip(),
        )
        self.assertEqual(
            json.loads(self.git("show", f"{merge}:vocabularies/macros.json")),
            {
                "macros": {
                    "alpha": "local-alpha",
                    "shared": "local-shared + remote-shared",
                    "omega": "remote-omega",
                }
            },
        )
        self.assertEqual(
            self.git("show", f"{merge}:tools/qualc/emit.py"), MERGED_EMIT.strip()
        )
        self.assertFalse((run / "merge-conflict.json").exists())
        self.assertEqual(
            qc_parents.read_text().splitlines(),
            [f"{merge} {local_candidate} {remote_candidate}"],
        )
        self.assertEqual(qc_macros.read_text(), RESOLVED_MACROS)
        self.assertNotIn(
            "foreign.txt", self.git("ls-tree", "-r", "--name-only", merge).splitlines()
        )

    def test_recorded_resolution_reconciles_later_remote(self) -> None:
        macro_path = self.workspace / "vocabularies/macros.json"
        emit_path = self.workspace / "tools/qualc/emit.py"
        macro_path.parent.mkdir()
        emit_path.parent.mkdir(parents=True)
        macro_path.write_text(BASE_MACROS)
        emit_path.write_text(BASE_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-q", "-m", "Create the merge fixture baseline")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")

        state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, binding = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])
        remote_candidate = self.advance_remote(
            {
                "vocabularies/macros.json": REMOTE_MACROS,
                "tools/qualc/emit.py": RACE_REMOTE_EMIT,
            },
            "Advance the remote fixture",
        )

        macro_path.write_text(LOCAL_MACROS)
        emit_path.write_text(RACE_LOCAL_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        tasks_path = self.workspace / "specs/001-fixture/tasks.md"
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "specs/001-fixture/tasks.md")
        (run / "commit-message.txt").write_text("Implement the local merge candidate\n")
        (run / "commit-paths.txt").write_text(
            "vocabularies/macros.json\ntools/qualc/emit.py\n"
        )
        conflicted, failed = self.flow(
            "advance", run_id, state["occurrence_id"], "executed"
        )
        self.assertEqual(
            conflicted.returncode, 1, conflicted.stdout + conflicted.stderr
        )
        self.assertEqual(failed["current_step_id"], "git-push-execute")
        local_candidate = self.git("rev-parse", "HEAD")
        self.assertNotEqual(local_candidate, remote_candidate)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            remote_candidate,
        )
        recorded_checkpoint = run / "merge-conflict.json"
        self.assertTrue(recorded_checkpoint.is_file())

        macro_path.write_text(RESOLVED_MACROS)
        emit_path.write_text(RACE_RESOLVED_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        foreign = self.workspace / "foreign.bin"
        foreign.write_bytes(b"\x00protected unstaged bytes\n")
        later_remote = self.advance_remote(
            {"concurrent.txt": "newer concurrent work\n"},
            "Advance main after the conflict resolution",
        )
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(
            self.git("merge-base", "--is-ancestor", remote_candidate, later_remote),
            "",
        )

        qc_parents = self.workspace.parent / "race-pre-push-parents"
        hook = self.workspace / ".git/hooks/pre-push"
        hook.write_text(
            "#!/bin/sh\n"
            'refs=$(mktemp)\ncat > "$refs"\n'
            f'python3 \'{HELPER}\' guard-push "$2" "$refs" || exit $?\n'
            f"git show -s --format=%H%x20%P HEAD >> '{qc_parents}'\n"
        )
        hook.chmod(0o755)

        resumed, published = self.flow("resume", run_id)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        self.assertIn("converge", published["gate"]["step_id"].split(":"))
        merge = self.git("rev-parse", "HEAD")
        intermediate = self.git("show", "-s", "--format=%P", merge).split()
        self.assertEqual(len(intermediate), 2)
        self.assertEqual(intermediate[1], later_remote)
        self.assertEqual(
            self.git("show", "-s", "--format=%P", intermediate[0]),
            f"{local_candidate} {remote_candidate}",
        )
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), merge)
        self.assertEqual(
            self.git("merge-base", "--is-ancestor", remote_candidate, merge), ""
        )
        self.assertEqual(
            self.git("show", f"{merge}:vocabularies/macros.json"),
            RESOLVED_MACROS.strip(),
        )
        self.assertEqual(
            self.git("show", f"{merge}:tools/qualc/emit.py"),
            RACE_RESOLVED_EMIT.strip(),
        )
        self.assertEqual(
            self.git("show", f"{merge}:concurrent.txt"), "newer concurrent work"
        )
        self.assertFalse(recorded_checkpoint.exists())
        self.assertEqual(foreign.read_bytes(), b"\x00protected unstaged bytes\n")
        self.assertNotIn(
            "foreign.bin", self.git("ls-tree", "-r", "--name-only", merge).splitlines()
        )
        self.assertEqual(
            qc_parents.read_text().splitlines(),
            [f"{merge} {intermediate[0]} {later_remote}"],
        )
        native_state = json.loads((run / "state.json").read_text())
        self.assertEqual(
            native_state["step_results"]["git-push-execute"]["output"]["data"][
                "published"
            ],
            merge,
        )

    def advance_remote(self, changes: dict[str, str], message: str) -> str:
        with tempfile.TemporaryDirectory(prefix="native-conflict-peer-") as peer:
            peer_env = {**self.env, "SPECKIT_TRIVIAL": "1"}
            subprocess.run(
                ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", peer],
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "config", "core.hooksPath", ".git/hooks"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            for name, content in changes.items():
                path = Path(peer) / name
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_text(content)
            subprocess.run(
                ["git", "add", "--", *changes], cwd=peer, env=self.env, check=True
            )
            subprocess.run(
                ["git", "commit", "-q", "-m", message],
                cwd=peer,
                env=peer_env,
                check=True,
            )
            subprocess.run(
                ["git", "push", "-q", "origin", "main"],
                cwd=peer,
                env=peer_env,
                check=True,
            )
            return subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=peer, env=self.env, text=True
            ).strip()

    def conflicted_run(
        self, seed_execute: bool = False
    ) -> tuple[Path, str, str, Path, Path]:
        macro_path = self.workspace / "vocabularies/macros.json"
        emit_path = self.workspace / "tools/qualc/emit.py"
        macro_path.parent.mkdir()
        emit_path.parent.mkdir(parents=True)
        macro_path.write_text(BASE_MACROS)
        emit_path.write_text(BASE_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-q", "-m", "Create the merge fixture baseline")
        self.git("push", "-q", "origin", "main")
        self.env.pop("SPECKIT_TRIVIAL")

        if seed_execute:
            seeded_run = self.native_run("specs/001-fixture")
            seeded_result, state = self.flow("next", seeded_run.name)
            self.assertEqual(seeded_result.returncode, 0, seeded_result.stderr)
            self.assertIn("execute", state["gate"]["step_id"].split(":"), state)
        else:
            state = self.to_execute("specs/001-fixture", TO_EXECUTE)
        run_id = state["run_id"]
        run = self.workspace / ".specify/workflows/runs" / run_id
        result, binding = self.flow("bind", run_id)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(binding["tasks"], ["T001"])
        remote_candidate = self.advance_remote(
            {
                "vocabularies/macros.json": REMOTE_MACROS,
                "tools/qualc/emit.py": REMOTE_EMIT,
            },
            "Advance the remote fixture",
        )
        macro_path.write_text(LOCAL_MACROS)
        emit_path.write_text(LOCAL_EMIT)
        self.git("add", "vocabularies/macros.json", "tools/qualc/emit.py")
        tasks_path = self.workspace / "specs/001-fixture/tasks.md"
        tasks_path.write_text(
            tasks_path.read_text().replace("- [ ] T001", "- [x] T001")
        )
        self.git("add", "specs/001-fixture/tasks.md")
        (run / "commit-message.txt").write_text("Implement the local merge candidate\n")
        (run / "commit-paths.txt").write_text(
            "vocabularies/macros.json\ntools/qualc/emit.py\n"
        )
        conflicted, failed = self.flow(
            "advance", run_id, state["occurrence_id"], "executed"
        )
        self.assertEqual(
            conflicted.returncode, 1, conflicted.stdout + conflicted.stderr
        )
        self.assertEqual(failed["current_step_id"], "git-push-execute")
        local_candidate = self.git("rev-parse", "HEAD")
        self.assertNotEqual(local_candidate, remote_candidate)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            remote_candidate,
        )
        self.assertTrue((run / "merge-conflict.json").is_file())
        return run, local_candidate, remote_candidate, macro_path, emit_path

    def assert_merge_published(
        self, run: Path, local: str, remote: str, expected: str
    ) -> None:
        resumed, published = self.flow("resume", run.name)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        self.assertIn("converge", published["gate"]["step_id"].split(":"))
        merge = self.git("rev-parse", "HEAD")
        self.assertEqual(
            self.git("show", "-s", "--format=%P", merge), f"{local} {remote}"
        )
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), merge)
        self.assertEqual(
            self.git("show", f"{merge}:vocabularies/macros.json"), expected.strip()
        )
        self.assertFalse((run / "merge-conflict.json").exists())

    def assert_asked_again(self, run: Path, local: str, remote: str) -> None:
        refused, failed = self.flow("resume", run.name)
        self.assertEqual(refused.returncode, 1)
        self.assertEqual(failed["current_step_id"], "git-push-execute")
        self.assertIn("vocabularies/macros.json", str(failed["failure_output"]))
        self.assertIn(f"speckit-flow resume {run.name}", str(failed["failure_output"]))
        recorded = json.loads((run / "merge-conflict.json").read_text())
        self.assertEqual((recorded["source"], recorded["remote"]), (local, remote))
        self.assertEqual(self.git("rev-parse", "HEAD"), local)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), remote
        )

    def test_source_already_published_resumes_current_main(self) -> None:
        run, local_candidate, remote_candidate, _, _ = self.conflicted_run(
            seed_execute=True
        )
        later_local = self.workspace / "later-local.txt"
        later_local.write_text("advance HEAD beyond the original source\n")
        self.git("add", "later-local.txt")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-q", "-m", "Advance local HEAD", "--", "later-local.txt")
        self.env.pop("SPECKIT_TRIVIAL")
        advanced_head = self.git("rev-parse", "HEAD")
        self.assertEqual(
            self.git("show", "-s", "--format=%P", advanced_head), local_candidate
        )
        with tempfile.TemporaryDirectory(prefix="native-conflict-publisher-") as peer:
            peer_env = {**self.env, "SPECKIT_TRIVIAL": "1"}
            subprocess.run(
                ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", peer],
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "config", "core.hooksPath", ".git/hooks"],
                cwd=peer,
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "fetch", "-q", str(self.workspace), advanced_head],
                cwd=peer,
                env=self.env,
                check=True,
            )
            subprocess.run(
                ["git", "merge", "-q", "-s", "ours", "--no-edit", "FETCH_HEAD"],
                cwd=peer,
                env=peer_env,
                check=True,
            )
            subprocess.run(
                ["git", "push", "-q", "origin", "main"],
                cwd=peer,
                env=peer_env,
                check=True,
            )
            current_main = subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=peer, env=self.env, text=True
            ).strip()
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), current_main)
        self.assertEqual(
            self.git("merge-base", "--is-ancestor", local_candidate, current_main),
            "",
        )
        foreign = self.workspace / "foreign.bin"
        foreign.write_bytes(b"\x00foreign staged bytes\n")
        self.git("add", "foreign.bin")
        foreign_oid = self.git("rev-parse", ":foreign.bin")

        resumed, published = self.flow("resume", run.name)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        self.assertIn("converge", published["gate"]["step_id"].split(":"))
        self.assertEqual(self.git("rev-parse", "HEAD"), current_main)
        self.assertEqual(
            self.git("show", "-s", "--format=%P", "HEAD"),
            f"{remote_candidate} {advanced_head}",
        )
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), current_main)
        self.assertEqual(self.git("rev-parse", ":foreign.bin"), foreign_oid)
        self.assertEqual(foreign.read_bytes(), b"\x00foreign staged bytes\n")
        self.assertNotIn(
            "foreign.bin", self.git("ls-tree", "-r", "--name-only", "HEAD").splitlines()
        )

    def test_unpublished_source_with_a_moved_remote_takes_its_resolution(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.conflicted_run(seed_execute=True)
        changed_remote = self.advance_remote(
            {"later-remote.txt": "current main does not contain the source\n"},
            "Move current main without the source",
        )
        push_attempts = self.workspace.parent / "unpublished-push-attempts"
        hook = self.workspace / ".git/hooks/pre-push"
        hook.write_text(
            f"#!/bin/sh\nprintf 'ordinary push attempted\\n' >> '{push_attempts}'\n"
        )
        hook.chmod(0o755)
        refused, failed = self.flow("resume", run.name)
        self.assertEqual(refused.returncode, 1)
        self.assertIn("Stage exactly the conflict paths", str(failed["failure_output"]))
        self.assertFalse(push_attempts.exists())
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        resumed, _ = self.flow("resume", run.name)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        merged = self.git("show", "-s", "--format=%P", "HEAD").split()
        self.assertEqual(merged[1], changed_remote)
        self.assertEqual(
            self.git("show", "-s", "--format=%P", merged[0]), f"{local_candidate} {remote_candidate}"
        )
        self.assertEqual(self.git("show", "HEAD:vocabularies/macros.json"), RESOLVED_MACROS.strip())

    def changed_local_candidate(self, committed: str) -> tuple[Path, str, str]:
        run, local_candidate, remote_candidate, macro_path, _ = self.conflicted_run()
        macro_path.write_text(committed)
        later = self.workspace / "later.txt"
        later.write_text("a later local commit\n")
        self.git("add", "vocabularies/macros.json", "later.txt")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git(
            "commit",
            "-q",
            "-m",
            "Move the local candidate",
            "--",
            "vocabularies/macros.json",
            "later.txt",
        )
        self.env.pop("SPECKIT_TRIVIAL")
        changed_local = self.git("rev-parse", "HEAD")
        self.assertEqual(
            self.git("show", "-s", "--format=%P", changed_local), local_candidate
        )
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        self.assertEqual(
            set(self.git("diff", "--cached", "--name-only", "HEAD").splitlines()),
            {"vocabularies/macros.json"},
        )
        return run, changed_local, remote_candidate

    def test_same_revisions_resume_staged_resolution(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.conflicted_run()
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        self.assert_merge_published(
            run, local_candidate, remote_candidate, RESOLVED_MACROS
        )

    def test_changed_local_without_a_conflict_publishes(self) -> None:
        run, changed_local, remote_candidate = self.changed_local_candidate(REMOTE_MACROS)
        self.assert_merge_published(run, changed_local, remote_candidate, REMOTE_MACROS)

    def test_changed_local_asks_again_and_publishes(self) -> None:
        run, changed_local, remote_candidate = self.changed_local_candidate(MOVED_MACROS)
        self.assert_asked_again(run, changed_local, remote_candidate)
        self.assert_merge_published(run, changed_local, remote_candidate, RESOLVED_MACROS)

    def test_a_record_of_another_revision_gives_way(self) -> None:
        run, changed_local, remote_candidate = self.changed_local_candidate(MOVED_MACROS)
        self.assert_asked_again(run, changed_local, remote_candidate)
        (self.workspace / "again.txt").write_text("a commit after the record\n")
        self.git("add", "again.txt")
        self.env["SPECKIT_TRIVIAL"] = "1"
        self.git("commit", "-q", "-m", "Move the branch again", "--", "again.txt")
        self.env.pop("SPECKIT_TRIVIAL")
        moved = self.git("rev-parse", "HEAD")
        self.assert_asked_again(run, moved, remote_candidate)
        self.assert_merge_published(run, moved, remote_candidate, RESOLVED_MACROS)

    def test_a_remote_that_conflicts_again_is_asked_again(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.conflicted_run()
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        changed_remote = self.advance_remote(
            {"vocabularies/macros.json": LOCAL_MACROS}, "Move the remote candidate"
        )
        refused, failed = self.flow("resume", run.name)
        self.assertEqual(refused.returncode, 1)
        self.assertIn(f"speckit-flow resume {run.name}", str(failed["failure_output"]))
        merged = self.git("rev-parse", "HEAD")
        self.assertEqual(
            self.git("show", "-s", "--format=%P", merged), f"{local_candidate} {remote_candidate}"
        )
        macro_path.write_text(LOCAL_MACROS)
        self.git("add", "vocabularies/macros.json")
        self.assert_merge_published(run, merged, changed_remote, LOCAL_MACROS)


if __name__ == "__main__":
    unittest.main()
