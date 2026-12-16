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
            self.git(f"show {merge}:vocabularies/macros.json"),
            RESOLVED_MACROS.strip(),
        )
        self.assertEqual(
            json.loads(self.git(f"show {merge}:vocabularies/macros.json")),
            {
                "macros": {
                    "alpha": "local-alpha",
                    "shared": "local-shared + remote-shared",
                    "omega": "remote-omega",
                }
            },
        )
        self.assertEqual(
            self.git(f"show {merge}:tools/qualc/emit.py"), MERGED_EMIT.strip()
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


if __name__ == "__main__":
    unittest.main()
