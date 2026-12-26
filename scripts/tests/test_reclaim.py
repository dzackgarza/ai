import configparser
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
import zipfile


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
        for name in ("systemic-investigation.yml", "git-stage.py"):
            shutil.copy2(source / "spec-kit/workflows" / name, shared / "spec-kit/workflows")
        binary = shared / "spec-kit/workflows/formal/.lake/build/bin/flow"
        binary.parent.mkdir(parents=True)
        binary.symlink_to(source / "spec-kit/workflows/formal/.lake/build/bin/flow")
        shutil.copy2(source / "spec-kit/workflows/formal/manifest.json", shared / "spec-kit/workflows/formal")
        self.env = {
            **os.environ,
            "HOME": str(self.home),
            "TMPDIR": str(self.home),
            "XDG_DATA_HOME": str(self.home / ".local/share"),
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
                "systemic-investigation",
                "reclaim-fixture",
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
        self.git("init", "-q", "-b", "main", broken_repo)
        self.spec_kit(broken_repo)
        broken = root / "a-broken"
        self.git("worktree", "add", "-q", "--detach", broken, cwd=broken_repo)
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
        self.assertEqual(
            (self.workspace / ".specify/memory/constitution.md").read_text(),
            "Follow the approved task order.\n",
        )

    def test_reclaim_returns_blocks_of_an_independent_published_worktree(self):
        self.spec_kit(self.workspace)
        payload = self.workspace / "published.bin"
        payload.write_bytes(b"\x5a" * 131072)
        self.git("add", "published.bin")
        self.git("commit", "-q", "-m", "Publish recoverable fixture")
        self.git("push", "-q", "-u", "origin", "main")
        root = self.home / "ai/.worktrees"
        delivered = root / "z-delivered"
        self.git("worktree", "add", "-q", "--detach", delivered)
        broken_repo = self.home / "broken-source"
        self.git("init", "-q", "-b", "main", broken_repo)
        self.spec_kit(broken_repo)
        broken = self.home / "gitclones/.worktrees/a-broken"
        self.git("worktree", "add", "-q", "--detach", broken, cwd=broken_repo)
        (broken / "preserved.txt").write_text("unique work\n")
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
        evidence = result.stdout + result.stderr + measurement
        self.assertEqual(result.returncode, 1, evidence)
        self.assertFalse(delivered.exists(), evidence)
        trash = self.home / ".local/state/worker-scratch-clean/trash"
        self.assertFalse((trash / "files/z-delivered/published.bin").exists(), evidence)
        self.assertFalse((trash / "info/z-delivered.trashinfo").exists(), evidence)
        self.assertEqual((broken / "preserved.txt").read_text(), "unique work\n")
        self.assertEqual(payload.read_bytes(), b"\x5a" * 131072)
        print(measurement, flush=True)

    def test_home_reclaims_an_independent_generated_tree_after_a_checkout_read_failure(
        self,
    ):
        scratch = self.home / "tmp"
        scratch.mkdir()
        repo = self.home / "gitclones/project"
        self.git("init", "-q", repo)
        generated = repo / ".scratch/disposable"
        generated.mkdir(parents=True)
        (generated / "output").write_text("generated output\n")
        (repo / "canonical.txt").write_text("canonical source\n")
        broken_repo = self.home / "home-broken-source"
        self.git("init", "-q", "-b", "main", broken_repo)
        self.spec_kit(broken_repo)
        broken = self.home / "gitclones/.worktrees/a-broken"
        self.git("worktree", "add", "-q", "--detach", broken, cwd=broken_repo)
        (broken / "preserved.txt").write_text("unique work\n")
        registration = broken_repo / ".git/worktrees/a-broken/gitdir"
        self.addCleanup(os.chmod, registration, 0o600)
        registration.chmod(0)
        for path in (broken, *broken.rglob("*")):
            os.utime(path, (1, 1))
        target = self.home / "blocked/checkout"
        target.mkdir(parents=True)
        (target / "preserved").write_text("unavailable work\n")
        (repo.parent / "lattice-database").symlink_to(
            "../blocked/checkout", target_is_directory=True
        )
        self.addCleanup(os.chmod, target.parent, 0o700)
        os.chmod(target.parent, 0)
        cache = self.home / "uv"
        env = dict(self.env, TMPDIR=str(scratch), UV_CACHE_DIR=str(cache))
        wheel = self.home / "probe_pkg-0.0.1-py3-none-any.whl"

        def build_wheel(value):
            with zipfile.ZipFile(wheel, "w") as archive:
                archive.writestr("probe_pkg.py", f"VALUE = {value}\n")
                archive.writestr(
                    "probe_pkg-0.0.1.dist-info/METADATA",
                    "Metadata-Version: 2.1\nName: probe-pkg\nVersion: 0.0.1\n",
                )
                archive.writestr(
                    "probe_pkg-0.0.1.dist-info/WHEEL",
                    "Wheel-Version: 1.0\nGenerator: fixture\nRoot-Is-Purelib: true\nTag: py3-none-any\n",
                )
                archive.writestr(
                    "probe_pkg-0.0.1.dist-info/RECORD",
                    "probe_pkg.py,,\nprobe_pkg-0.0.1.dist-info/METADATA,,\n"
                    "probe_pkg-0.0.1.dist-info/WHEEL,,\nprobe_pkg-0.0.1.dist-info/RECORD,,\n",
                )

        for value in (41, 42):
            build_wheel(value)
            subprocess.run(
                [
                    "uv",
                    "pip",
                    "install",
                    "--offline",
                    "--target",
                    self.home / f"target-{value}",
                    wheel,
                ],
                env=env,
                check=True,
                capture_output=True,
                text=True,
                timeout=60,
            )
        self.assertEqual(len(list(cache.glob("archive-v0/*/probe_pkg.py"))), 2)
        process_trace = self.home / "home-clean.process"
        result = subprocess.run(
            [
                "strace",
                "-ff",
                "--seccomp-bpf",
                "-s",
                "4096",
                "-e",
                "trace=execve,wait4,exit_group",
                "-o",
                process_trace,
                "/usr/bin/python3",
                Path(__file__).resolve().parents[1] / "home-clean",
            ],
            env=env,
            capture_output=True,
            text=True,
            timeout=60,
        )
        trace = "".join(
            f"{path.name}\n{path.read_text()}"
            for path in sorted(self.home.glob("home-clean.process*"))
        )
        print(trace, flush=True)
        os.chmod(target.parent, 0o700)
        evidence = result.stdout + result.stderr + trace
        self.assertEqual(result.returncode, 1, evidence)
        completed = []
        for path in sorted(self.home.glob("home-clean.process*")):
            process = path.read_text()
            execution = re.search(
                r'execve\("[^"]*/trash-empty", '
                r'\["trash-empty", "--trash-dir", "(?P<directory>[^"]+)", "-f"\], '
                r"(?P<outcome>[^\n]*(?:= 0|<unfinished \.\.\.>))\s*$",
                process,
                re.MULTILINE,
            )
            if execution is None:
                continue
            directory = Path(execution["directory"])
            if directory.parent != self.home or not directory.name.startswith(
                ".clean-"
            ):
                continue
            succeeded = execution["outcome"].rstrip().endswith("= 0") or re.search(
                r"<... execve resumed>\)\s*=\s*0", process
            )
            self.assertIsNotNone(succeeded, evidence)
            self.assertIn("+++ exited with 0 +++", process, evidence)
            completed.append(directory)
        self.assertEqual(len(completed), 1, evidence)
        self.assertFalse(generated.exists(), evidence)
        self.assertEqual((target / "preserved").read_text(), "unavailable work\n")
        self.assertEqual((broken / "preserved.txt").read_text(), "unique work\n")
        self.assertEqual((repo / "canonical.txt").read_text(), "canonical source\n")
        self.assertEqual(
            [
                entry.read_text()
                for entry in sorted(cache.glob("archive-v0/*/probe_pkg.py"))
            ],
            ["VALUE = 42\n"],
        )
        self.assertEqual(
            (self.home / "target-42/probe_pkg.py").read_text(), "VALUE = 42\n"
        )

    def test_home_reclaims_only_eligible_home_trash_across_regrowth_and_failures(self):
        scratch = self.home / "tmp"
        scratch.mkdir()
        repo = self.home / "gitclones/project"
        self.git("init", "-q", repo)
        home_trash = self.home / ".local/share/Trash"
        env = dict(self.env, TMPDIR=str(scratch), UV_CACHE_DIR=str(self.home / "uv"))

        def trash(path):
            subprocess.run(
                ["trash", "--", path],
                env=env,
                check=True,
                capture_output=True,
                text=True,
                timeout=10,
            )
            return home_trash / "files" / path.name

        def generated(name, marker):
            source = repo / ".scratch" / name
            source.mkdir(parents=True)
            (source / "payload.bin").write_bytes(marker * 131072)
            return trash(source) / "payload.bin"

        unpublished = self.home / "research/unpublished"
        self.git("init", "-q", "-b", "main", unpublished)
        (unpublished / "work.txt").write_text("committed but unpublished\n")
        self.git("add", "work.txt", cwd=unpublished)
        self.git("commit", "-q", "-m", "unpublished research", cwd=unpublished)
        trashed_unpublished = trash(unpublished)
        unique = self.home / "research/unique.bin"
        unique.parent.mkdir(exist_ok=True)
        unique.write_text("unique research\n")
        trashed_unique = trash(unique)
        unknown = self.home / "misc/unknown.bin"
        unknown.parent.mkdir()
        unknown.write_text("unattributed\n")
        trashed_unknown = trash(unknown)
        active_payload = generated("active", b"\x41")
        unmeasured = self.home / "misc/unmeasured.bin"
        unmeasured.write_text("unreadable metadata\n")
        trashed_unmeasured = trash(unmeasured)
        unmeasured_info = home_trash / "info/unmeasured.bin.trashinfo"
        self.addCleanup(os.chmod, unmeasured_info, 0o600)
        os.chmod(unmeasured_info, 0)
        first_payload = generated("disposable-first", b"\x42")
        (repo / ".scratch").rmdir()
        self.assertEqual(first_payload.stat().st_nlink, 1)
        first_blocks = first_payload.stat().st_blocks * 512
        self.assertGreaterEqual(first_blocks, 131072)
        cleaner = Path(__file__).resolve().parents[1] / "home-clean"
        free_before = shutil.disk_usage(self.home).free
        with active_payload.open("rb") as active_reference:
            first = subprocess.run(
                ["/usr/bin/python3", cleaner],
                env=env,
                capture_output=True,
                text=True,
                timeout=60,
            )
            free_after_first = shutil.disk_usage(self.home).free
            self.assertFalse(first_payload.exists(), first.stdout + first.stderr)
            self.assertFalse(
                (home_trash / "info/disposable-first.trashinfo").exists(),
                first.stdout + first.stderr,
            )
            second_payload = generated("disposable-second", b"\x43")
            stuck_payload = generated("stuck", b"\x44")
            (repo / ".scratch").rmdir()
            self.addCleanup(os.chmod, stuck_payload.parent, 0o700)
            os.chmod(stuck_payload.parent, 0o500)
            second_blocks = second_payload.stat().st_blocks * 512
            self.assertEqual(second_payload.stat().st_nlink, 1)
            self.assertGreaterEqual(second_blocks, 131072)
            second = subprocess.run(
                ["/usr/bin/python3", cleaner],
                env=env,
                capture_output=True,
                text=True,
                timeout=60,
            )
            free_after_second = shutil.disk_usage(self.home).free
            evidence = first.stdout + first.stderr + second.stdout + second.stderr
            self.assertFalse(second_payload.exists(), evidence)
            self.assertFalse(
                (home_trash / "info/disposable-second.trashinfo").exists(), evidence
            )
            self.assertEqual(active_reference.read(), b"\x41" * 131072)
        self.assertEqual(first.returncode, 1, evidence)
        self.assertEqual(second.returncode, 1, evidence)
        os.chmod(stuck_payload.parent, 0o700)
        self.assertEqual(stuck_payload.read_bytes(), b"\x44" * 131072)
        self.assertEqual(active_payload.read_bytes(), b"\x41" * 131072)
        self.assertEqual(
            (trashed_unpublished / "work.txt").read_text(),
            "committed but unpublished\n",
        )
        self.assertEqual(trashed_unique.read_text(), "unique research\n")
        self.assertEqual(trashed_unknown.read_text(), "unattributed\n")
        self.assertEqual(unmeasured_info.stat().st_mode & 0o777, 0)
        self.assertEqual(trashed_unmeasured.read_text(), "unreadable metadata\n")
        print(
            f"home-Trash blocks={first_blocks + second_blocks} "
            f"free_before={free_before} free_after_first={free_after_first} "
            f"free_after_second={free_after_second}",
            flush=True,
        )

    def reap_process(self, process):
        if process.poll() is None:
            process.terminate()
        process.wait(timeout=10)

    def mounted(self, path):
        return subprocess.run(
            ["mountpoint", "-q", str(path)], capture_output=True, timeout=10
        )

    def stop_mount_process(self, process, mount, trace):
        if self.mounted(mount).returncode == 0:
            self.command("fusermount3", "-u", mount)
        self.assertEqual(process.wait(timeout=10), 0, trace.read_text())
        self.assertEqual(self.mounted(mount).returncode, 32)
        print(f"unmounted {mount}", trace.read_text(), flush=True)

    def start_mount_process(self, arguments, mount, trace_name, env):
        trace = self.home / trace_name
        output = trace.open("w")
        process = subprocess.Popen(
            list(map(str, arguments)),
            env=env,
            stdout=output,
            stderr=subprocess.STDOUT,
        )
        self.addCleanup(output.close)
        self.addCleanup(self.stop_mount_process, process, mount, trace)
        deadline = time.monotonic() + 10
        while self.mounted(mount).returncode != 0:
            if process.poll() is not None or time.monotonic() >= deadline:
                self.fail(trace.read_text())
            time.sleep(0.02)
        return process

    def wait_for_eviction(self, path):
        deadline = time.monotonic() + 15
        while path.exists():
            if time.monotonic() >= deadline:
                self.fail(f"Named cache generation remains allocated: {path}")
            time.sleep(0.05)
        print(f"evicted {path} free={shutil.disk_usage(self.home).free}", flush=True)

    def cache_entry(self, cache, name):
        matches = list(cache.glob(f"vfs/**/{name}"))
        self.assertEqual(len(matches), 1, str(matches))
        return matches[0]

    def assert_allocated(self, path):
        entry = path.stat()
        print(
            f"{path} bytes={entry.st_blocks * 512} links={entry.st_nlink} "
            f"free={shutil.disk_usage(self.home).free}", flush=True
        )
        self.assertEqual(entry.st_nlink, 1)
        self.assertGreaterEqual(entry.st_blocks * 512, 131072)

    def assert_remote_content(self, remote, name, content):
        result = self.command("rclone", "lsjson", remote / name, "--stat", "--hash")
        data = json.loads(result.stdout)
        print(name, data["Size"], data["Hashes"]["sha256"], flush=True)
        self.assertEqual(data["Name"], name)
        self.assertEqual(data["Size"], len(content))
        self.assertEqual(data["Hashes"]["sha256"], hashlib.sha256(content).hexdigest())

    def start_rclone_mount(self, remote, max_size, max_age):
        mount = self.home / f"mount-{remote.name}-{max_age}"
        cache = self.home / f"cache-{remote.name}-{max_age}"
        mount.mkdir()
        cache.mkdir()
        arguments = [
            "rclone",
            "mount",
            remote,
            mount,
            "--read-only",
            "--direct-io",
            "--vfs-cache-mode",
            "full",
            "--cache-dir",
            cache,
            "--vfs-cache-max-size",
            max_size,
            "--vfs-cache-max-age",
            max_age,
            "--vfs-cache-poll-interval",
            "1s",
            "--buffer-size",
            "1M",
            "--vfs-read-chunk-size",
            "128K",
            "--vfs-read-chunk-streams",
            "0",
        ]
        service = configparser.ConfigParser()
        service.read(Path(__file__).resolve().parents[2] / "dotfiles/systemd/rclone-vfs.conf")
        key, value = service["Service"]["Environment"].split("=", 1)
        process = self.start_mount_process(
            arguments, mount, f"rclone-{remote.name}-{max_age}.log",
            {**self.env, key: value},
        )
        print(f"native mount pid={process.pid} remote={remote} cache={cache}")
        return mount, cache

    def require_rack_tools(self):
        installed = Path.home() / ".local/state/rack-remote-container-probe-20261208/tools"
        if not (installed / "usr/bin/squashfuse_ll").is_file():
            self.skipTest(f"The image mount needs the rack container tools in {installed}.")

    def prepare_paths(self, name):
        state = self.home / ".local/state"
        directory = state / "rack-working-set-cloud-storage-20261209"
        tools = state / "rack-remote-container-probe-20261208/tools"
        (directory / "images").mkdir(parents=True)
        tools.parent.mkdir()
        tools.symlink_to(Path.home() / tools.relative_to(self.home))
        (self.home / "bin").mkdir()
        (self.home / "bin/rootlesskit").symlink_to(Path.home() / "bin/rootlesskit")
        (self.home / "bin/rclone").symlink_to(shutil.which("rclone"))
        self.remote = self.home / "remote"
        self.remote.mkdir()
        config = self.home / "rclone.conf"
        config.write_text("[dropbox]\ntype = local\n")
        self.env = {k: v for k, v in self.env.items() if not k.startswith("RCLONE_")}
        self.env["RCLONE_CONFIG"] = str(config)
        self.source = self.home / "unique-research"
        self.source.mkdir()
        self.unique = self.source / "input.bin"
        self.unique.write_bytes(b"A" * 131072)
        self.stage = directory / f"images/{name}.sqfs"
        self.archive = (
            self.remote / "Cloud Archive/rack-container-runtime/working-set"
            / f"{name}-20261209.sqfs"
        )
        self.probe = directory / f"{name}-probe"
        self.lower = directory / f"{name}-lower"
        self.build = directory / f"{name}.build.log"
        self.build.write_text(
            self.command(
                "mksquashfs", self.source, self.stage, "-noappend", "-no-progress",
                "-processors", "1", "-comp", "zstd", "-b", "1048576"
            ).stdout
        )
        self.prepare = [
            Path(__file__).resolve().parents[1] / "prepare-tree.sh",
            name, self.source,
        ]
        return directory

    def run_preparation(self):
        result = subprocess.run(
            self.prepare, cwd=self.remote, env=self.env, capture_output=True,
            text=True, timeout=20
        )
        print(result.stdout, result.stderr, f"exit={result.returncode}", flush=True)
        return result.returncode

    def mount_archive(self, mount):
        self.require_rack_tools()
        mount.mkdir()
        return self.start_mount_process(
            [self.home / ".local/state/rack-remote-container-probe-20261208/tools/usr/bin/squashfuse_ll",
             "-f", "-o", "ro", self.stage, mount],
            mount, f"{mount.name}.log", self.env,
        )

    def test_prepare_tree_verified_generation_is_an_idempotent_noop(self):
        self.require_rack_tools()
        name = "shared-mathlib-fixture"
        directory = self.prepare_paths(name)
        content = self.stage.read_bytes()
        build = self.build.stat().st_mtime_ns
        self.assertEqual(self.run_preparation(), 0)
        self.assertFalse(self.stage.exists())
        self.assert_remote_content(self.archive.parent, self.archive.name, content)
        verified = directory / f"{name}.verified"
        receipt = directory / f"{name}.env"
        records = [verified, receipt, self.archive, directory / "prepared.tsv"]
        before = [(p.stat().st_mtime_ns, p.read_bytes()) for p in records]
        self.assertEqual(self.run_preparation(), 0)
        self.assertEqual(before, [(p.stat().st_mtime_ns, p.read_bytes()) for p in records])
        self.assertEqual(self.unique.read_bytes(), b"A" * 131072)
        self.assertEqual(self.build.stat().st_mtime_ns, build)
        self.assertEqual(list(self.remote.rglob("*.sqfs")), [self.archive])
        self.assertFalse(self.stage.exists())
        self.assertEqual(self.mounted(self.lower).returncode, 32)
        self.assertFalse(self.probe.is_mount())

    def test_prepare_tree_resumes_after_closing_an_unused_probe(self):
        name = "shared-mathlib-interrupted"
        directory = self.prepare_paths(name)
        content = self.stage.read_bytes()
        build = self.build.stat().st_mtime_ns
        self.archive.parent.mkdir(parents=True)
        shutil.copy2(self.stage, self.archive)
        identity = self.archive.stat()
        probe = self.mount_archive(self.probe)
        self.assertEqual(self.run_preparation(), 0)
        self.assertEqual(self.unique.read_bytes(), b"A" * 131072)
        self.assert_remote_content(self.archive.parent, self.archive.name, content)
        self.assertEqual(self.archive.stat().st_ino, identity.st_ino)
        self.assertEqual(self.archive.stat().st_mtime_ns, identity.st_mtime_ns)
        self.assertEqual(list(self.remote.rglob("*.sqfs")), [self.archive])
        self.assertEqual(self.build.stat().st_mtime_ns, build)
        self.assertEqual(list(self.stage.parent.iterdir()), [])
        self.assertEqual(
            (directory / "prepared.tsv").read_text(), f"{name}\t{self.source}\n"
        )
        self.assertTrue((directory / f"{name}.verified").is_file())
        self.assertFalse(self.lower.is_mount())
        self.assertFalse(self.probe.is_mount())
        self.assertEqual(probe.wait(timeout=5), 0)

    def test_prepare_tree_preserves_a_referenced_probe_and_staged_generation(self):
        name = "shared-mathlib-busy"
        directory = self.prepare_paths(name)
        content = self.stage.read_bytes()
        probe = self.mount_archive(self.probe)
        busy = subprocess.Popen(["/usr/bin/sleep", "30"], cwd=self.probe)
        self.addCleanup(self.reap_process, busy)
        with (self.probe / "input.bin").open("rb") as live:
            result = self.run_preparation()
            self.assertIsNone(busy.poll())
            self.assertIsNone(probe.poll())
            self.assertTrue(self.probe.is_mount())
            self.assertEqual(live.read(), b"A" * 131072)
            self.assertEqual(self.unique.read_bytes(), b"A" * 131072)
            self.assertNotEqual(result, 0)
            self.assertEqual(self.stage.read_bytes(), content)
            self.assertFalse(any(self.remote.iterdir()))
            self.assertFalse((directory / f"{name}.verified").exists())

    def test_prepare_tree_retains_generation_after_upload_failure(self):
        name = "shared-mathlib-unavailable"
        directory = self.prepare_paths(name)
        content = self.stage.read_bytes()
        self.archive.parent.mkdir(parents=True)
        self.archive.write_bytes(b"unpublished remote generation")
        self.addCleanup(self.archive.parent.chmod, 0o700)
        self.archive.parent.chmod(0)
        self.assertNotEqual(self.run_preparation(), 0)
        self.archive.parent.chmod(0o700)
        self.assertEqual(self.archive.read_bytes(), b"unpublished remote generation")
        self.assertEqual(self.stage.read_bytes(), content)
        self.assertEqual(self.unique.read_bytes(), b"A" * 131072)
        self.assertFalse((directory / f"{name}.verified").exists())
        self.assertFalse(self.lower.is_mount())
        self.assertFalse(self.probe.is_mount())

    def test_prepare_tree_retains_generation_after_remote_inspection_failure(self):
        self.require_rack_tools()
        name = "shared-mathlib-inspection"
        directory = self.prepare_paths(name)
        content = self.stage.read_bytes()
        output = directory / f"{name}.remote.json"
        os.mkfifo(output)
        trace = directory / "prepare.trace"
        with trace.open("w") as log:
            producer = subprocess.Popen(
                ["bash", "-x", *self.prepare], cwd=self.remote, env=self.env,
                stdout=log, stderr=subprocess.STDOUT,
            )
            self.addCleanup(self.reap_process, producer)
            deadline = time.monotonic() + 20
            while "+ rclone lsjson " not in trace.read_text():
                if producer.poll() is not None or time.monotonic() >= deadline:
                    self.fail(trace.read_text())
                time.sleep(0.02)
            self.assertEqual(self.archive.read_bytes(), content)
            self.addCleanup(self.archive.parent.chmod, 0o700)
            self.archive.parent.chmod(0)
            with os.fdopen(os.open(output, os.O_RDONLY | os.O_NONBLOCK), "rb"):
                status = producer.wait(timeout=10)
            self.archive.parent.chmod(0o700)
        print(trace.read_text(), f"producer exit={status}", flush=True)
        self.assertEqual(status, 3)
        self.assertEqual(self.archive.read_bytes(), content)
        self.assertEqual(self.stage.read_bytes(), content)
        self.assertEqual(self.unique.read_bytes(), b"A" * 131072)
        self.assertFalse((directory / f"{name}.verified").exists())
        self.assertFalse((directory / f"{name}.env").exists())
        self.assertFalse((directory / "prepared.tsv").exists())

    def test_prepare_tree_does_not_shadow_an_active_runtime_mount(self):
        name = "shared-mathlib-active"
        directory = self.prepare_paths(name)
        lower = self.lower
        process = self.mount_archive(lower)
        self.unique.write_bytes(b"B" * 131072)
        receipt = directory / f"{name}.env"
        receipt.write_text(f"TARGET={self.source}\nIMAGE={self.stage}\n")
        before = receipt.read_bytes()
        overlap = []
        with (lower / "input.bin").open("rb") as active_payload:
            self.assertEqual(active_payload.read(), b"A" * 131072)
            result = subprocess.Popen(
                self.prepare, cwd=self.remote,
                env=self.env,
                stdout=subprocess.PIPE,
                stderr=subprocess.STDOUT,
                text=True,
            )
            self.addCleanup(self.reap_process, result)
            deadline = time.monotonic() + 20
            while result.poll() is None:
                if time.monotonic() >= deadline:
                    self.fail("Preparation exceeded the verification deadline")
                matches = [
                    line
                    for line in Path("/proc/self/mountinfo").read_bytes().splitlines()
                    if len(line.split()) > 4
                    and os.fsdecode(line.split()[4]).replace("\\040", " ") == str(lower)
                ]
                if len(matches) > 1:
                    overlap.extend(matches)
                time.sleep(0.001)
            stdout, _ = result.communicate()
            print(f"{stdout}\noverlapping mount records={len(overlap)}", flush=True)
            self.assertNotEqual(result.returncode, 0, stdout)
            self.assertIsNone(process.poll())
            active_payload.seek(0)
            self.assertEqual(active_payload.read(), b"A" * 131072)
            self.assertEqual(self.unique.read_bytes(), b"B" * 131072)
            self.assertEqual(self.mounted(lower).returncode, 0)
            self.assertEqual(receipt.read_bytes(), before)
            self.assertFalse(self.probe.is_mount())
            self.assertFalse(any(self.remote.iterdir()))
            self.assertFalse(overlap, "\n".join(overlap[:4]) + stdout)
            comparison_path = directory / f"{name}.compare.log"
            comparison = (
                comparison_path.read_text() if comparison_path.is_file() else ""
            )
            self.assertIn("input.bin", comparison, stdout)

    def test_rclone_evicts_closed_named_generations_and_preserves_live_research(self):
        remote = self.home / "remote"
        remote.mkdir()
        a = b"\x41" * 131072
        b = b"\x42" * 131072
        for name, content in (("generation-a.sqfs", a), ("generation-b.sqfs", b)):
            (remote / name).write_bytes(content)
        research = self.home / "unique-research.bin"
        research.write_bytes(b"unique research that must not change\n")
        mount, cache = self.start_rclone_mount(remote, "192K", "1h")
        self.assertEqual((mount / "generation-a.sqfs").read_bytes(), a)
        cached_a = self.cache_entry(cache, "generation-a.sqfs")
        self.assert_allocated(cached_a)
        self.assert_remote_content(remote, "generation-a.sqfs", a)
        self.assertEqual((mount / "generation-b.sqfs").read_bytes(), b)
        cached_b = self.cache_entry(cache, "generation-b.sqfs")
        self.wait_for_eviction(cached_a)
        self.assert_allocated(cached_b)
        self.assert_remote_content(remote, "generation-b.sqfs", b)
        with (mount / "generation-a.sqfs").open("rb") as active:
            self.assertEqual(active.read(), a)
            self.assert_allocated(cached_a)
            self.assertEqual((mount / "generation-b.sqfs").read_bytes(), b)
            self.assert_allocated(cached_b)
            time.sleep(2)
            self.assert_allocated(cached_a)
            active.seek(0)
            self.assertEqual(active.read(), a)
            self.assertEqual(self.mounted(mount).returncode, 0)
            self.assertEqual(
                research.read_bytes(), b"unique research that must not change\n"
            )
        self.assertEqual((mount / "generation-b.sqfs").read_bytes(), b)
        self.wait_for_eviction(cached_a)
        self.assert_allocated(cached_b)
        self.assert_remote_content(remote, "generation-a.sqfs", a)
        self.assert_remote_content(remote, "generation-b.sqfs", b)
        self.assertEqual(
            research.read_bytes(), b"unique research that must not change\n"
        )

    def test_rclone_stale_eviction_and_busy_unmount(self):
        remote = self.home / "remote"
        remote.mkdir()
        a = b"A" * 131072
        (remote / "generation-a.sqfs").write_bytes(a)
        research = self.home / "unique-research.bin"
        research.write_bytes(b"unique research that must not change\n")
        stale_mount, stale_cache = self.start_rclone_mount(remote, "4M", "1s")
        self.assertEqual((stale_mount / "generation-a.sqfs").read_bytes(), a)
        stale_a = self.cache_entry(stale_cache, "generation-a.sqfs")
        self.assert_allocated(stale_a)
        self.wait_for_eviction(stale_a)
        self.assert_remote_content(remote, "generation-a.sqfs", a)
        self.assertEqual(
            research.read_bytes(), b"unique research that must not change\n"
        )
        busy = subprocess.Popen(["/usr/bin/sleep", "30"], cwd=stale_mount)
        self.addCleanup(self.reap_process, busy)
        failed_unmount = subprocess.run(
            ["fusermount3", "-u", str(stale_mount)],
            capture_output=True,
            text=True,
            timeout=10,
        )
        self.assertNotEqual(
            failed_unmount.returncode,
            0,
            failed_unmount.stdout + failed_unmount.stderr,
        )
        print(f"busy unmount exit={failed_unmount.returncode}", failed_unmount.stderr)
        self.assertIsNone(busy.poll())
        self.assertEqual(self.mounted(stale_mount).returncode, 0)
        self.assert_remote_content(remote, "generation-a.sqfs", a)
        self.assertEqual(
            research.read_bytes(), b"unique research that must not change\n"
        )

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

    def test_lane_index_does_not_assign_a_publication_alias_as_another_owner(self):
        self.spec_kit(self.workspace)
        owner = self.workspace / ".workers/50"
        publication = self.workspace / ".scratch/publication"
        for checkout in (owner, publication):
            checkout.parent.mkdir(parents=True, exist_ok=True)
            self.git("worktree", "add", "-q", "--detach", checkout)
        run_id = self.cycle(owner)["run_id"]
        runs = Path(".specify/workflows/runs")
        original = owner / runs / run_id
        alias = publication / runs / run_id
        alias.parent.mkdir(parents=True)
        alias.symlink_to(original, target_is_directory=True)

        lanes = json.loads(self.command(self.runner, "lanes").stdout)
        self.assertEqual([row["run_id"] for row in lanes[".workers/50"]], [run_id])
        self.assertEqual(lanes[".scratch/publication"], [])
        self.assertEqual(alias.resolve(), original.resolve())
        self.assertTrue((original / "state.json").is_file())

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
