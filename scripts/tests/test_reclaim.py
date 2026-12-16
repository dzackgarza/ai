import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


class ReclaimTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(
            self.enterContext(tempfile.TemporaryDirectory(prefix="reclaim-test-"))
        )
        shared = self.home / "ai"
        source = Path(__file__).resolve().parents[2]
        self.workspace = self.home / "project"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        shutil.copy2(
            source / "spec-kit/workflows/openmath-orchestrator.yml",
            shared / "spec-kit/workflows",
        )
        self.env = {
            **os.environ,
            "HOME": str(self.home),
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null",
        }
        for name in (
            "SPECKIT_TRIVIAL",
            "GIT_INDEX_FILE",
            "SPECKIT_GIT_RUN",
            "SPECKIT_GIT_STEP",
            "SPECKIT_COMMIT_MESSAGE_FILE",
        ):
            self.env.pop(name, None)
        self.workspace.mkdir()
        self.git(
            "init",
            "-q",
            "--bare",
            "-b",
            "main",
            self.home / "remote.git",
            cwd=self.home,
        )
        self.git("init", "-q", "-b", "main")
        self.git("remote", "add", "origin", self.home / "remote.git")

    def command(self, *args, cwd=None, root=None):
        variables = {**self.env, "SPECIFY_INIT_DIR": str(root)} if root else self.env
        result = subprocess.run(
            list(map(str, args)),
            cwd=cwd or self.workspace,
            env=variables,
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def git(self, *args, cwd=None):
        return self.command(
            "git",
            "-c",
            "user.name=test",
            "-c",
            "user.email=test@example.invalid",
            *args,
            cwd=cwd,
        )

    def spec_kit(self, checkout):
        (checkout / ".gitignore").write_text(".specify/workflows/runs/\n")
        (checkout / ".specify/memory").mkdir(parents=True)
        (checkout / ".specify/memory/constitution.md").write_text(
            "Follow the approved task order.\n"
        )
        (checkout / ".specify/integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        self.git("add", ".", cwd=checkout)
        self.git("commit", "-q", "-m", "Spec Kit project", cwd=checkout)

    def native_remote(self):
        hosted = self.home / "hosted.git"
        self.git("init", "-q", "--bare", "-b", "main", hosted, cwd=self.home)
        transport = self.home / "transport"
        transport.write_text(
            '#!/bin/sh\ncase "$*" in\n'
            f"*git-receive-pack*) exec git-receive-pack '{hosted}';;\n"
            f"*) exec git-upload-pack '{hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.env["GIT_SSH_COMMAND"] = str(transport)
        self.git("remote", "set-url", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git("config", "speckit.nativeGit", "true")
        self.git("push", "-q", "origin", "main")
        return hosted, transport

    def completed_run(self, worktree, workflow_name, revisions, published=None):
        run = worktree / ".specify/workflows/runs/aaaa1111"
        run.mkdir(parents=True)
        source = Path(__file__).resolve().parents[2]
        shutil.copy2(
            source / "spec-kit/workflows" / workflow_name, run / "workflow.yml"
        )
        results = {}
        if published is not None:
            results["git-push-execute"] = {
                "type": "shell",
                "status": "completed",
                "output": {"data": {"published": published}},
            }
        state = {
            "run_id": "aaaa1111",
            "workflow_id": workflow_name.removesuffix(".yml"),
            "status": "completed",
            "step_results": results,
        }
        (run / "state.json").write_text(json.dumps(state) + "\n")
        if revisions is not None:
            (run / "units.jsonl").write_text(
                "".join(
                    json.dumps({"unit": "1", "tasks": ["T001"], "sha": revision}) + "\n"
                    for revision in revisions
                )
            )
        return run

    def cycle(self, checkout):
        return json.loads(
            self.command(
                self.runner,
                "start",
                "--workflow",
                "openmath-orchestrator",
                "cycle:reclaim",
                cwd=checkout,
                root=checkout,
            ).stdout
        )

    def test_hourly_cleanup_finds_abandoned_linked_work_without_a_final_dispatch(self):
        self.spec_kit(self.workspace)
        self.git("push", "-q", "-u", "origin", "main")
        self.env["TMPDIR"] = str(self.home)
        root = self.home / "ai/.worktrees"
        delivered = root / "context-policy"
        paused = root / "coord-recovery"
        dirty = root / "coord-edit"
        opencode = self.home / ".local/share/opencode/worktree/project/branch"
        for tree in (delivered, paused, dirty, opencode):
            self.git("worktree", "add", "-q", "--detach", tree)
        run = self.cycle(paused)
        (dirty / "note.txt").write_text("unpublished")
        for tree in (delivered, paused, dirty, opencode):
            for path in (tree, *tree.rglob("*")):
                os.utime(path, (1, 1))
        cleaner = Path(__file__).resolve().parents[1] / "worker-scratch-clean"
        self.command(sys.executable, cleaner)
        self.assertFalse(delivered.exists())
        self.assertFalse(opencode.exists())
        self.assertEqual((dirty / "note.txt").read_text(), "unpublished")
        self.assertTrue(
            (
                paused / ".specify/workflows/runs" / run["run_id"] / "state.json"
            ).is_file()
        )
        self.assertNotIn(
            str(delivered), self.git("worktree", "list", "--porcelain").stdout
        )

    def test_idle_builds_in_a_paused_worktree_are_reclaimed_without_removing_the_work(
        self,
    ):
        self.spec_kit(self.workspace)
        self.env["TMPDIR"] = str(self.home)
        tree = self.home / "gitclones/.worktrees/research"
        self.git("worktree", "add", "-q", "--detach", tree)
        run = self.cycle(tree)
        project = tree / "dsls/nbdsl"
        package = project / ".lake/packages/mathlib"
        module = package / ".lake/build/lib/lean/Mathlib/Algebra.olean"
        cache = project / "target/debug/incremental/example/session/dep-graph.bin"
        for output in (module, cache):
            output.parent.mkdir(parents=True)
            output.write_bytes(b"generated")
        (tree / ".gitignore").write_text(".lake/\ntarget/\n")
        (project / "Cargo.toml").write_text(
            '[package]\nname = "example"\nversion = "1.0.0"\n'
        )
        (project / "target/CACHEDIR.TAG").write_text(
            "Signature: 8a477f597d28d172789f06886806bc55\n"
        )
        (package / "lakefile.lean").write_text("import Lake\n")
        source = package / "Algebra.lean"
        source.write_text("def exampleValue := 1\n")
        result = module.with_name("result.txt")
        result.write_text("retained result")
        for path in (tree, *tree.rglob("*")):
            os.utime(path, (1, 1))
        cleaner = Path(__file__).resolve().parents[1] / "worker-scratch-clean"
        with cache.open("rb"):
            self.command(sys.executable, cleaner)
            self.assertTrue(cache.exists())
        self.command(sys.executable, cleaner)
        self.assertFalse(module.exists())
        self.assertFalse(cache.exists())
        self.command(sys.executable, cleaner)
        self.assertEqual(source.read_text(), "def exampleValue := 1\n")
        self.assertEqual(result.read_text(), "retained result")
        self.assertTrue(
            (tree / ".specify/workflows/runs" / run["run_id"] / "state.json").is_file()
        )

    def test_worker_reclaims_an_independent_checkout_after_a_git_read_failure(self):
        self.spec_kit(self.workspace)
        self.git("push", "-q", "-u", "origin", "main")
        root = self.home / "gitclones/.worktrees"
        delivered = root / "z-delivered"
        self.git("worktree", "add", "-q", "--detach", delivered)
        broken_repo = self.home / "broken-source"
        subprocess.run(["git", "init", "-q", "-b", "main", broken_repo], check=True)
        self.spec_kit(broken_repo)
        broken = root / "a-broken"
        subprocess.run(
            ["git", "-C", broken_repo, "worktree", "add", "-q", "--detach", broken],
            check=True,
        )
        (broken / "preserved.txt").write_text("unique work\n")
        packed_refs = broken_repo / ".git/packed-refs"
        packed_refs.mkdir()
        for tree in (delivered, broken):
            for path in (tree, *tree.rglob("*")):
                os.utime(path, (1, 1))
        result = subprocess.run(
            [
                sys.executable,
                Path(__file__).resolve().parents[1] / "worker-scratch-clean",
            ],
            env=self.env,
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertFalse(delivered.exists(), result.stdout + result.stderr)
        self.assertEqual(
            (broken / "preserved.txt").read_text(),
            "unique work\n",
            result.stdout + result.stderr,
        )

    def test_reclaim_returns_blocks_of_an_independent_published_worktree(self):
        self.spec_kit(self.workspace)
        payload = self.workspace / "published.bin"
        payload.write_bytes(b"\x5a" * 131072)
        self.git("add", "published.bin")
        self.git("commit", "-q", "-m", "Publish recoverable fixture")
        self.git("push", "-q", "-u", "origin", "main")
        root = self.home / "gitclones/.worktrees"
        delivered = root / "z-delivered"
        self.git("worktree", "add", "-q", "--detach", delivered)
        broken_repo = self.home / "broken-source"
        subprocess.run(["git", "init", "-q", "-b", "main", broken_repo], check=True)
        self.spec_kit(broken_repo)
        broken = root / "a-broken"
        subprocess.run(
            ["git", "-C", broken_repo, "worktree", "add", "-q", "--detach", broken],
            check=True,
        )
        (broken_repo / ".git/packed-refs").mkdir()
        for tree in (delivered, broken):
            for path in (tree, *tree.rglob("*")):
                os.utime(path, (1, 1))
        recoverable = delivered / "published.bin"
        self.assertEqual(recoverable.stat().st_nlink, 1)
        reclaimed = recoverable.stat().st_blocks * 512
        self.assertGreaterEqual(reclaimed, 131072)
        free_before = shutil.disk_usage(self.home).free
        result = subprocess.run(
            [
                sys.executable,
                Path(__file__).resolve().parents[1] / "worker-scratch-clean",
            ],
            env=self.env,
            capture_output=True,
            text=True,
            timeout=60,
        )
        free_after = shutil.disk_usage(self.home).free
        measurement = f"recoverable blocks={reclaimed} free_before={free_before} free_after={free_after}"
        self.assertEqual(
            result.returncode, 1, result.stdout + result.stderr + measurement
        )
        self.assertFalse(
            delivered.exists(), result.stdout + result.stderr + measurement
        )
        self.assertEqual(payload.read_bytes(), b"\x5a" * 131072)
        print(measurement, flush=True)

    def test_home_reclaims_an_independent_generated_tree_after_a_checkout_read_failure(
        self,
    ):
        scratch = self.home / "tmp"
        scratch.mkdir()
        repo = self.home / "gitclones/project"
        subprocess.run(["git", "init", "-q", repo], check=True)
        generated = repo / ".scratch/disposable"
        generated.mkdir(parents=True)
        (generated / "output").write_text("generated output\n")
        target = self.home / "blocked/checkout"
        target.mkdir(parents=True)
        (target / "preserved").write_text("unavailable work\n")
        (repo.parent / "lattice-database").symlink_to(
            "../blocked/checkout", target_is_directory=True
        )
        self.addCleanup(os.chmod, target.parent, 0o700)
        os.chmod(target.parent, 0)
        env = dict(self.env, TMPDIR=str(scratch), UV_CACHE_DIR=str(self.home / "uv"))
        result = subprocess.run(
            [
                "/usr/bin/python3",
                Path(__file__).resolve().parents[1] / "home-clean",
            ],
            env=env,
            capture_output=True,
            text=True,
            timeout=60,
        )
        os.chmod(target.parent, 0o700)
        self.assertEqual(result.returncode, 1, result.stdout + result.stderr)
        self.assertFalse(generated.exists(), result.stdout + result.stderr)
        self.assertEqual((target / "preserved").read_text(), "unavailable work\n")

    def test_reclaim_removes_only_worktrees_that_are_clean_pushed_and_have_no_open_run(
        self,
    ):
        home, workspace = self.home, self.workspace
        self.spec_kit(workspace)
        self.git("push", "-q", "-u", "origin", "main")
        for name in ("delivered", "dirty", "unpushed", "running", "locked"):
            self.git("worktree", "add", "-q", "-b", name, home / name)
        self.git("worktree", "lock", home / "locked")
        (home / "dirty/note.txt").write_text("not committed\n")
        (home / "unpushed/work.txt").write_text("committed, on no remote branch\n")
        self.git("add", ".", cwd=home / "unpushed")
        self.git("commit", "-q", "-m", "local work", cwd=home / "unpushed")
        cycle = self.cycle(home / "running")

        report = json.loads(self.command(self.runner, "reclaim").stdout)

        self.assertEqual(report["removed"], [str(home / "delivered")], report)
        self.assertEqual(
            {Path(entry["path"]).name: entry["reason"] for entry in report["kept"]},
            {
                "dirty": "it has uncommitted or untracked files",
                "unpushed": "its HEAD is on no remote branch",
                "running": f"run {cycle['run_id']} is paused",
                "locked": "fatal: cannot remove a locked working tree;\nuse 'remove -f -f' to override or unlock first",
            },
            report,
        )
        self.assertFalse((home / "delivered").exists())
        self.assertEqual(
            (home / "unpushed/work.txt").read_text(), "committed, on no remote branch\n"
        )
        self.assertEqual((home / "dirty/note.txt").read_text(), "not committed\n")
        self.assertEqual(
            json.loads((workspace / ".specify/workflows/reclaim.json").read_text()),
            report,
        )
        self.assertEqual(self.git("status", "--porcelain").stdout, "")

    def test_a_main_checkout_with_no_spec_kit_and_no_index_yet_indexes_and_keeps_the_worktree_that_holds_a_run(
        self,
    ):
        home, workspace = self.home, self.workspace
        (workspace / "README.md").write_text(
            "A checkout from before the project had Spec Kit.\n"
        )
        self.git("add", ".")
        self.git("commit", "-q", "-m", "base")
        self.git("push", "-q", "-u", "origin", "main")
        self.git("worktree", "add", "-q", "-b", "task", home / "task")
        self.spec_kit(home / "task")
        self.git("push", "-q", "-u", "origin", "task", cwd=home / "task")
        cycle = self.cycle(home / "task")
        shutil.rmtree(workspace / ".specify")

        lanes = json.loads(self.command(self.runner, "lanes").stdout)
        report = json.loads(self.command(self.runner, "reclaim").stdout)

        self.assertEqual(
            [(entry["run_id"], entry["state"]) for entry in lanes["../task"]],
            [(cycle["run_id"], "paused")],
            lanes,
        )
        self.assertEqual(report["removed"], [], report)
        self.assertEqual(
            report["kept"],
            [
                {
                    "path": str(home / "task"),
                    "reason": f"run {cycle['run_id']} is paused",
                }
            ],
            report,
        )
        self.assertEqual(self.git("status", "--porcelain").stdout, "")

    def test_native_main_reclaim_requires_every_delivery_revision(self):
        home, workspace = self.home, self.workspace
        self.spec_kit(workspace)
        hosted, transport = self.native_remote()
        transport_text = transport.read_text()
        self.git(
            "worktree", "add", "-q", "-b", "topic-native", home / "native-delivered"
        )
        tree = home / "native-delivered"
        (tree / "delivered.txt").write_text("delivered\n")
        self.git("add", "delivered.txt", cwd=tree)
        self.git("commit", "-q", "-m", "deliver on topic", cwd=tree)
        delivered = self.git("rev-parse", "HEAD", cwd=tree).stdout.strip()
        self.git("push", "-q", "origin", "topic-native", cwd=tree)
        run = self.completed_run(tree, "owner-sdd.yml", [delivered], delivered)

        def reclaim_kept(reason):
            report = json.loads(self.command(self.runner, "reclaim").stdout)
            self.assertEqual(report["removed"], [], report)
            self.assertEqual(
                report["kept"], [{"path": str(tree), "reason": reason}], report
            )
            self.assertTrue(tree.exists())

        reclaim_kept("its delivered revisions are not on the fetched native main")
        (run / "units.jsonl").write_text(
            json.dumps({"unit": "1", "tasks": ["T001"], "sha": "0" * 40}) + "\n"
        )
        reclaim_kept("a required delivery revision is unresolved")
        (run / "units.jsonl").write_text(
            json.dumps({"unit": "1", "tasks": ["T001"], "sha": delivered}) + "\n"
        )
        transport.write_text("#!/bin/sh\nexit 1\n")
        transport.chmod(0o755)
        reclaim_kept("fetching the owned native main failed")
        transport.write_text(transport_text)
        transport.chmod(0o755)
        self.git("push", "-q", "origin", "topic-native:refs/heads/main")
        report = json.loads(self.command(self.runner, "reclaim").stdout)
        self.assertEqual(report["removed"], [str(tree)], report)
        self.assertFalse(tree.exists())

    def test_non_native_reclaim_retains_remote_branch_rule(self):
        home, workspace = self.home, self.workspace
        self.spec_kit(workspace)
        self.native_remote()
        self.git("worktree", "add", "-q", "-b", "topic-plain", home / "plain-delivered")
        tree = home / "plain-delivered"
        (tree / "delivered.txt").write_text("topic only\n")
        self.git("add", "delivered.txt", cwd=tree)
        self.git("commit", "-q", "-m", "deliver on topic", cwd=tree)
        self.git("push", "-q", "origin", "topic-plain", cwd=tree)
        self.completed_run(tree, "openmath-orchestrator.yml", None, None)
        report = json.loads(self.command(self.runner, "reclaim").stdout)
        self.assertEqual(report["removed"], [str(tree)], report)
        self.assertFalse(tree.exists())


if __name__ == "__main__":
    unittest.main()
