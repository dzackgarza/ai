"""Real Git worktrees through speckit-flow lanes."""

import json
from pathlib import Path
import unittest

import test_reclaim


class LaneIndexTest(unittest.TestCase):
    def setUp(self):
        self.repo = test_reclaim.ReclaimTest()
        self.addCleanup(self.repo.doCleanups)
        self.repo.setUp()

    def test_lane_index_does_not_assign_a_publication_alias_as_another_owner(self):
        self.repo.spec_kit(self.repo.workspace)
        owner = self.repo.workspace / ".workers/50"
        publication = self.repo.workspace / ".scratch/publication"
        for checkout in (owner, publication):
            checkout.parent.mkdir(parents=True, exist_ok=True)
            self.repo.git("worktree", "add", "-q", "--detach", checkout)
        run_id = self.repo.cycle(owner)["run_id"]
        runs = Path(".specify/workflows/runs")
        original = owner / runs / run_id
        alias = publication / runs / run_id
        alias.parent.mkdir(parents=True)
        alias.symlink_to(original, target_is_directory=True)

        lanes = json.loads(self.repo.command(self.repo.runner, "lanes").stdout)
        self.assertEqual([row["run_id"] for row in lanes[".workers/50"]], [run_id])
        self.assertEqual(lanes[".scratch/publication"], [])
        self.assertEqual(alias.resolve(), original.resolve())
        self.assertTrue((original / "state.json").is_file())

if __name__ == "__main__":
    unittest.main()
