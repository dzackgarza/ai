from __future__ import annotations

import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_task_bound_commits import TO_EXECUTE, HELPER, REPOSITORY, TaskBoundCommitTest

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
LEGACY_HELPER_REVISION = "0f249a4b42310effe199834b1b60f9e9d9432171"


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

    def prepare_legacy_runtime(self) -> Path:
        runtime = self.workspace / "native-runtime"
        shutil.copytree(
            REPOSITORY / "spec-kit/workflows",
            runtime / "spec-kit/workflows",
            ignore=shutil.ignore_patterns(".venv", "__pycache__", ".owner-sdd.lock"),
        )
        (runtime / "scripts").mkdir()
        for name in (
            "speckit-flow",
            "commission_digest.py",
            "lean_actions.py",
            "lean_statement.py",
            "systemic_investigation.py",
            "native_operations.py",
        ):
            shutil.copy2(REPOSITORY / "scripts" / name, runtime / "scripts" / name)
        legacy = subprocess.check_output(
            [
                "git",
                "-C",
                str(REPOSITORY),
                "show",
                f"{LEGACY_HELPER_REVISION}:spec-kit/workflows/git-stage.py",
            ],
            text=True,
        )
        (runtime / "spec-kit/workflows/git-stage.py").write_text(legacy)
        self.env["PATH"] = f"{runtime / 'scripts'}:{self.env['PATH']}"
        return runtime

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

    def legacy_conflict(
        self, apply_fix: bool, seed_execute: bool = False
    ) -> tuple[Path, str, str, Path, Path]:
        runtime = self.prepare_legacy_runtime()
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
            seeded_run = self.native_run("specs/001-fixture", repository=runtime)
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
        self.assertFalse((run / "merge-conflict.json").exists())
        if apply_fix:
            (runtime / "spec-kit/workflows/git-stage.py").write_text(HELPER.read_text())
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

    def assert_resume_refused(self, run: Path, local: str, remote: str) -> None:
        refused, failed = self.flow("resume", run.name)
        self.assertEqual(refused.returncode, 1)
        self.assertEqual(failed["current_step_id"], "git-push-execute")
        self.assertFalse((run / "merge-conflict.json").exists())
        self.assertEqual(self.git("rev-parse", "HEAD"), local)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"), remote
        )

    def test_legacy_source_already_published_resumes_current_main(self) -> None:
        run, local_candidate, remote_candidate, _, _ = self.legacy_conflict(
            True, seed_execute=True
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

    def test_legacy_published_source_readback_preserves_divergent_head(self) -> None:
        run, local_candidate, remote_candidate, _, _ = self.legacy_conflict(
            True, seed_execute=True
        )
        later_local = self.workspace / "later-local.txt"
        later_local.write_text("advance HEAD beyond current main\n")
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
                ["git", "fetch", "-q", str(self.workspace), local_candidate],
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
        unpublished_head = subprocess.run(
            ["git", "merge-base", "--is-ancestor", advanced_head, current_main],
            cwd=self.workspace,
            env=self.env,
        )
        self.assertEqual(unpublished_head.returncode, 1)
        foreign = self.workspace / "foreign.bin"
        foreign.write_bytes(b"\x00foreign staged bytes\n")
        self.git("add", "foreign.bin")
        foreign_oid = self.git("rev-parse", ":foreign.bin")

        resumed, published = self.flow("resume", run.name)
        self.assertEqual(resumed.returncode, 0, resumed.stdout + resumed.stderr)
        self.assertIn("converge", published["gate"]["step_id"].split(":"))
        self.assertEqual(self.git("rev-parse", "HEAD"), advanced_head)
        self.assertEqual(self.git("show", "-s", "--format=%P", "HEAD"), local_candidate)
        self.git("fetch", "-q", "origin", "main")
        self.assertEqual(self.git("rev-parse", "FETCH_HEAD"), current_main)
        self.assertEqual(
            self.git("--git-dir", str(self.hosted), "rev-parse", "main"),
            current_main,
        )
        state = json.loads((run / "state.json").read_text())
        self.assertEqual(
            state["step_results"]["git-push-execute"]["output"]["data"]["published"],
            local_candidate,
        )
        self.assertEqual(self.git("rev-parse", ":foreign.bin"), foreign_oid)
        self.assertEqual(foreign.read_bytes(), b"\x00foreign staged bytes\n")
        self.assertNotIn(
            "foreign.bin", self.git("ls-tree", "-r", "--name-only", "HEAD").splitlines()
        )

    def test_legacy_unpublished_source_retains_remote_revision_refusal(self) -> None:
        run, local_candidate, _, _, _ = self.legacy_conflict(True, seed_execute=True)
        changed_remote = self.advance_remote(
            {"later-remote.txt": "current main does not contain the source\n"},
            "Move current main without the legacy source",
        )
        push_attempts = self.workspace.parent / "legacy-negative-push-attempts"
        hook = self.workspace / ".git/hooks/pre-push"
        hook.write_text(
            f"#!/bin/sh\nprintf 'ordinary push attempted\\n' >> '{push_attempts}'\n"
        )
        hook.chmod(0o755)
        self.assert_resume_refused(run, local_candidate, changed_remote)
        self.assertFalse(push_attempts.exists())

    def changed_local_candidate(self, apply_fix: bool) -> tuple[Path, str, str]:
        run, local_candidate, remote_candidate, macro_path, _ = self.legacy_conflict(
            apply_fix
        )
        macro_path.write_text(REMOTE_MACROS)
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

    def test_legacy_same_revisions_resume_staged_resolution(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.legacy_conflict(
            True
        )
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        self.assert_merge_published(
            run, local_candidate, remote_candidate, RESOLVED_MACROS
        )

    def test_legacy_changed_local_publishes(self) -> None:
        run, changed_local, remote_candidate = self.changed_local_candidate(False)
        self.assert_merge_published(run, changed_local, remote_candidate, REMOTE_MACROS)

    def test_changed_local_retains_revision_refusal(self) -> None:
        run, changed_local, remote_candidate = self.changed_local_candidate(True)
        self.assert_resume_refused(run, changed_local, remote_candidate)

    def test_legacy_changed_remote_publishes(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.legacy_conflict(
            False
        )
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        changed_remote = self.advance_remote(
            {
                "vocabularies/macros.json": LOCAL_MACROS,
                "later-remote.txt": "a later remote commit\n",
            },
            "Move the remote candidate",
        )
        self.assert_merge_published(run, local_candidate, changed_remote, LOCAL_MACROS)

    def test_legacy_changed_remote_retains_revision_refusal(self) -> None:
        run, local_candidate, remote_candidate, macro_path, _ = self.legacy_conflict(
            True
        )
        macro_path.write_text(RESOLVED_MACROS)
        self.git("add", "vocabularies/macros.json")
        changed_remote = self.advance_remote(
            {
                "vocabularies/macros.json": LOCAL_MACROS,
                "later-remote.txt": "a later remote commit\n",
            },
            "Move the remote candidate",
        )
        self.assert_resume_refused(run, local_candidate, changed_remote)


if __name__ == "__main__":
    unittest.main()
