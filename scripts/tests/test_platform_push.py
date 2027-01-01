import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

HELPER = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
RUN = "5824d43d"
STEP = "git-push-reproduce"


class PlatformPushTest(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="platform-push-")
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.hosted = root / "hosted.git"
        self.attached = root / "projects/p-f1595a14bfb1401c85c6ee2525d7ac43/repo"
        transport = root / "transport"
        transport.write_text(
            '#!/bin/sh\ncase "$*" in\n'
            "*git-receive-pack*) echo \"fatal: could not read Username for 'https://github.com': No such device or address\" >&2; exit 128;;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.hook_log = root / "pre-push.log"
        self.env = {
            **os.environ,
            "GIT_CONFIG_GLOBAL": os.devnull,
            "GIT_SSH_COMMAND": str(transport),
            "GIT_AUTHOR_NAME": "fixture",
            "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture",
            "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
        }
        for name in ("SPECKIT_TRIVIAL", "SPECKIT_GIT_RUN", "SPECKIT_GIT_STEP"):
            self.env.pop(name, None)
        subprocess.run(
            ["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True
        )
        seed = root / "seed"
        subprocess.run(["git", "init", "-q", "-b", "main", str(seed)], check=True)
        (seed / "README.md").write_text("fixture\n")
        self.git(seed, "add", "README.md")
        self.git(seed, "commit", "-q", "-m", "Start the fixture")
        self.git(seed, "push", "-q", str(self.hosted), "main")
        self.attached.parent.mkdir(parents=True)
        self.clone(self.attached)

    def git(self, cwd, *args):
        return subprocess.run(
            ["git", *args],
            cwd=cwd,
            env=self.env,
            capture_output=True,
            text=True,
            check=True,
        ).stdout.strip()

    def clone(self, path):
        subprocess.run(
            ["git", "clone", "-q", "git@github.com:dzackgarza/fixture.git", str(path)],
            env=self.env,
            check=True,
        )
        self.git(path, "config", "speckit.nativeGit", "true")
        self.git(path, "config", "core.hooksPath", ".git/hooks")
        hook = path / ".git/hooks/pre-push"
        hook.write_text(
            '#!/bin/sh\nrefs=$(mktemp)\ncat > "$refs"\n'
            f"cat \"$refs\" >> '{self.hook_log}'\n"
            f'exec \'{HELPER}\' stage guard-push "$2" "$refs"\n'
        )
        hook.chmod(0o755)

    def checkpoint(self, checkout):
        (checkout / "work.txt").write_text("checkpoint\n")
        self.git(checkout, "add", "work.txt")
        self.git(checkout, "commit", "-q", "-m", "Land the checkpoint")
        runs = checkout / ".specify/workflows/runs" / RUN
        runs.mkdir(parents=True)
        (runs / "state.json").write_text(
            json.dumps(
                {
                    "run_id": RUN,
                    "workflow_id": "owner-sdd",
                    "status": "running",
                    "current_step_id": STEP,
                    "inputs": {},
                    "step_results": {},
                }
            )
        )
        return self.git(checkout, "rev-parse", "HEAD")

    def push_step(self, checkout):
        return subprocess.run(
            [str(HELPER), "stage", "push"],
            cwd=checkout,
            env={**self.env, "SPECKIT_GIT_RUN": RUN, "SPECKIT_GIT_STEP": STEP},
            capture_output=True,
            text=True,
        )

    def remote_main(self):
        return self.git(self.hosted, "rev-parse", "main")

    def platform_push(self, commit):
        self.git(
            self.attached,
            "push",
            "-q",
            "--no-verify",
            str(self.hosted),
            f"{commit}:refs/heads/main",
        )

    def test_separate_clone_publishes_through_platform_push_after_read_back(self):
        clone = self.attached / ".workers/50"
        clone.parent.mkdir()
        self.clone(clone)
        start = self.remote_main()
        commit = self.checkpoint(clone)

        refused = self.push_step(clone)

        self.assertNotEqual(refused.returncode, 0)
        self.assertEqual(self.remote_main(), start)
        fetch = f"git -C {self.attached} fetch {clone} {commit}"
        call = f'github_push {{"branch": "main", "commit": "{commit}"}}'
        resume = f"speckit-flow resume {RUN}"
        self.assertIn(fetch, refused.stderr)
        self.assertIn(call, refused.stderr)
        self.assertIn(resume, refused.stderr)
        self.assertLess(refused.stderr.index(fetch), refused.stderr.index(call))
        self.assertLess(refused.stderr.index(call), refused.stderr.index(resume))
        self.assertEqual(
            self.hook_log.read_text().split(),
            ["HEAD", commit, "refs/heads/main", start],
        )

        unpublished = self.push_step(clone)
        self.assertNotEqual(unpublished.returncode, 0)
        self.assertEqual(self.remote_main(), start)

        self.git(self.attached, "fetch", "-q", str(clone), commit)
        self.platform_push(commit)
        accepted = self.push_step(clone)

        self.assertEqual(accepted.returncode, 0, accepted.stderr)
        self.assertEqual(json.loads(accepted.stdout), {"published": commit})

    def test_attached_checkout_publishes_through_platform_push_after_read_back(self):
        start = self.remote_main()
        commit = self.checkpoint(self.attached)

        refused = self.push_step(self.attached)

        self.assertNotEqual(refused.returncode, 0)
        self.assertEqual(self.remote_main(), start)
        call = f'github_push {{"branch": "main", "commit": "{commit}"}}'
        self.assertIn(call, refused.stderr)

        self.platform_push(commit)
        accepted = self.push_step(self.attached)

        self.assertEqual(accepted.returncode, 0, accepted.stderr)
        self.assertEqual(json.loads(accepted.stdout), {"published": commit})


if __name__ == "__main__":
    unittest.main()
