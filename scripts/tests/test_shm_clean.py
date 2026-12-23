from __future__ import annotations

import os
import shlex
import shutil
import subprocess
import sys
import tempfile
import time
import unittest
from pathlib import Path


class ShmCleanTest(unittest.TestCase):
    def run_cleanup(
        self, root: Path, setup: str = "", mounts: tuple[tuple[Path, str], ...] = ()
    ) -> subprocess.CompletedProcess[str]:
        script = Path(__file__).resolve().parents[1] / "shm-clean"
        command = (
            f"{setup}exec {shlex.quote(sys.executable)} {shlex.quote(str(script))}"
        )
        args = [
            shutil.which("bwrap"),
            "--unshare-all",
            "--share-net",
            "--bind",
            "/",
            "/",
            "--bind",
            str(root),
            "/dev/shm",
        ]
        for source, target in mounts:
            args.extend(["--bind", str(source), target])
        args.extend(
            [
                "--proc",
                "/proc",
                "--chmod",
                "1777",
                "/dev/shm",
                "--",
                "sh",
                "-c",
                command,
            ]
        )
        return subprocess.run(
            args, check=False, capture_output=True, text=True, timeout=30
        )

    def age(self, path: Path) -> None:
        old = time.time() - 2 * 86400
        os.utime(path, (old, old))

    def test_live_child_preserves_only_its_dependencies_and_recent_siblings(
        self,
    ) -> None:
        with tempfile.TemporaryDirectory(prefix="shm-clean-active-") as folder:
            root = Path(folder)
            orchestrator = root / "opencode-orchestrator"
            live = orchestrator / "live-vm" / "dependencies"
            live.mkdir(parents=True)
            held = live / "held-open-file"
            held.write_text("live VM state")
            stale = orchestrator / "stale-sibling"
            stale.mkdir()
            (stale / "payload").write_text("expired state")
            fresh = orchestrator / "fresh-sibling"
            fresh.mkdir()
            (fresh / "payload").write_text("recent state")
            mounted = orchestrator / "mounted-sibling"
            mounted.mkdir()
            (mounted / "payload").write_text("mounted state")
            for path in (
                held,
                live,
                live.parent,
                stale,
                stale / "payload",
                mounted,
                mounted / "payload",
                orchestrator,
            ):
                self.age(path)
            setup = f"exec 9<{shlex.quote(str(Path('/dev/shm/opencode-orchestrator/live-vm/dependencies/held-open-file')))}; "
            result = self.run_cleanup(
                root,
                setup,
                ((mounted, "/dev/shm/opencode-orchestrator/mounted-sibling"),),
            )
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(stale.exists())
            self.assertEqual(held.read_text(), "live VM state")
            self.assertEqual((fresh / "payload").read_text(), "recent state")
            self.assertEqual((mounted / "payload").read_text(), "mounted state")

    def test_overlong_candidate_does_not_abort_other_cleanup(self) -> None:
        with tempfile.TemporaryDirectory(prefix="shm-clean-overlong-") as folder:
            root = Path(folder)
            deep = root / "gittest.deep"
            deep.mkdir()
            self.age(deep)
            descriptor = os.open(deep, os.O_RDONLY | os.O_DIRECTORY)
            for _ in range(30):
                name = "a" * 180
                os.mkdir(name, dir_fd=descriptor)
                old = time.time() - 2 * 86400
                os.utime(".", (old, old), dir_fd=descriptor)
                os.utime(name, (old, old), dir_fd=descriptor)
                next_descriptor = os.open(
                    name, os.O_RDONLY | os.O_DIRECTORY, dir_fd=descriptor
                )
                os.close(descriptor)
                descriptor = next_descriptor
            self.addCleanup(os.close, descriptor)
            stale = root / "stale-after-overlong"
            stale.write_text("expired state")
            self.age(stale)
            fresh = root / "fresh-after-overlong"
            fresh.write_text("recent state")
            result = self.run_cleanup(root)
            self.assertEqual(result.returncode, 0, result.stderr)
            self.assertFalse(stale.exists())
            self.assertTrue(deep.is_dir())
            self.assertEqual(fresh.read_text(), "recent state")


if __name__ == "__main__":
    unittest.main()
