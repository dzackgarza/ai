import hashlib
import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
HELPER = REPOSITORY / "spec-kit/workflows/formal/.lake/build/bin/flow"


def commission_digest(commission):
    return hashlib.sha256(
        json.dumps(commission, sort_keys=True, separators=(",", ":"), ensure_ascii=False).encode()
    ).hexdigest()


REPAIR = "aaaa-1"
INVESTIGATION = "bbbb-2"
UNIT = "specs/001-fixture:T001"


class CommissionRepositoryTest(unittest.TestCase):
    def guard(self, repository):
        temp = tempfile.TemporaryDirectory(prefix="commission-repository-")
        self.addCleanup(temp.cleanup)
        workspace = Path(temp.name).resolve() / "work"
        subprocess.run(["git", "init", "-q", "-b", "main", str(workspace)], check=True)
        for arguments in (
            ("remote", "add", "origin", "git@github.com:dzackgarza/fixture.git"),
            ("config", "speckit.nativeGit", "true"),
        ):
            subprocess.run(["git", "-C", str(workspace), *arguments], check=True)
        runs = workspace / ".specify/workflows/runs"
        commission = {
            "repair_workflow": "owner-sdd",
            "enforcement": "pending",
            "checkout": str(workspace),
            "repository": repository,
            "delivery": {"kind": "native-main", "remote": "origin"},
        }
        states = {
            REPAIR: {"workflow_id": "owner-sdd", "status": "running"},
            INVESTIGATION: {"workflow_id": "systemic-investigation", "status": "running"},
        }
        for run, state in states.items():
            (runs / run).mkdir(parents=True)
            (runs / run / "state.json").write_text(
                json.dumps({**state, "run_id": run, "inputs": {"work_unit": UNIT}})
            )
        (runs / INVESTIGATION / "commission.json").write_text(
            json.dumps({"commission": commission, "sha256": commission_digest(commission)})
        )
        env = {**os.environ, "SPECKIT_GIT_RUN": REPAIR, "SPECKIT_GIT_STEP": "guard-commission-execute"}
        return subprocess.run(
            [str(HELPER), "stage", "guard-commission"],
            cwd=workspace, env=env, capture_output=True, text=True, timeout=30,
        )

    def test_commission_for_the_origin_repository_admits_a_feature_work_unit(self):
        result = self.guard("dzackgarza/fixture")
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)

    def test_commission_for_another_repository_is_refused_for_a_feature_work_unit(self):
        result = self.guard("dzackgarza/other")
        self.assertNotEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("no matching valid commission admits owner-sdd", result.stdout + result.stderr)
        self.assertIn(
            f"The commission of run {INVESTIGATION} does not admit it: it names the checkout",
            result.stdout + result.stderr,
        )


if __name__ == "__main__":
    unittest.main()
