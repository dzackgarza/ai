import json
import os
import shutil
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

FLOW = Path(__file__).resolve().parents[1] / "speckit-flow"
UNIT = "the parser drops a comment"
BRANCH = "refs/heads/unit-owners"


class UnitOwnersTest(unittest.TestCase):
    """Two clones of one repository, which share nothing but its remote."""

    def setUp(self):
        temp = tempfile.TemporaryDirectory(prefix="unit-owners-")
        self.addCleanup(temp.cleanup)
        self.root = Path(temp.name)
        self.hosted = self.root / "hosted.git"
        transport = self.root / "transport"
        transport.write_text(
            "#!/bin/sh\ncase \"$*\" in\n"
            f"*git-receive-pack*) exec git-receive-pack '{self.hosted}';;\n"
            f"*) exec git-upload-pack '{self.hosted}';;\nesac\n"
        )
        transport.chmod(0o755)
        self.env = {
            name: value for name, value in os.environ.items() if not name.startswith(("SPECKIT_", "GIT_", "SPECIFY_"))
        } | {
            "GIT_AUTHOR_NAME": "fixture", "GIT_AUTHOR_EMAIL": "fixture@example.invalid",
            "GIT_COMMITTER_NAME": "fixture", "GIT_COMMITTER_EMAIL": "fixture@example.invalid",
            "GIT_SSH_COMMAND": str(transport),
        }
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", str(self.hosted)], check=True)
        self.first = self.clone("first")
        self.second = self.clone("second")

    def clone(self, name):
        place = self.root / name
        subprocess.run(["git", "init", "-q", "-b", "main", str(place)], check=True)
        self.git(place, "remote", "add", "origin", "git@github.com:dzackgarza/fixture.git")
        self.git(place, "config", "speckit.nativeGit", "true")
        (place / ".specify").mkdir()
        (place / ".specify/integration.json").write_text(json.dumps({
            "version": "1.4.4", "integration_state_schema": 1, "installed_integrations": ["claude"],
            "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
            "integration": "claude", "default_integration": "claude",
        }))
        return place

    def git(self, place, *args, **options):
        return subprocess.run(
            ["git", *args], cwd=place, env=self.env, capture_output=True, text=True, check=True, **options
        ).stdout.strip()

    def begin(self, place, unit=UNIT):
        return subprocess.Popen(
            [FLOW, "start", "--workflow", "systemic-investigation", unit],
            cwd=place, env=self.env, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True,
        )

    def start(self, place, unit=UNIT):
        process = self.begin(place, unit)
        out, err = process.communicate(timeout=60)
        return process.returncode, json.loads(out) if out.strip() else None, err

    def table(self):
        return json.loads(self.git(self.hosted, "show", "-s", "--format=%b", BRANCH))

    def rewrite(self, table):
        tree = self.git(self.hosted, "mktree", input="")
        text = f"fixture\n\n{json.dumps(table)}\n"
        commit = self.git(self.hosted, "commit-tree", tree, "-p", BRANCH, input=text)
        self.git(self.hosted, "update-ref", BRANCH, commit)

    def test_a_second_clone_cannot_start_the_same_unit(self):
        code, state, err = self.start(self.first)
        self.assertEqual(code, 0, err)
        self.assertEqual([row["run"] for row in self.table()], [state["run_id"]])
        self.assertTrue((self.first / ".specify/workflows/runs" / state["run_id"]).is_dir())
        self.assertEqual(state["review_gates"]["the_clerk_has_it_reviewed"]["gates"], ["await-causal-review"])
        code, _, err = self.start(self.second)
        self.assertNotEqual(code, 0)
        self.assertIn(state["run_id"], err)
        self.assertFalse(any((self.second / ".specify/workflows").glob("runs/*/state.json")))
        code, other, err = self.start(self.second, "another defect")
        self.assertEqual(code, 0, err)
        self.assertEqual({row["run"] for row in self.table()}, {state["run_id"], other["run_id"]})

    def test_of_two_starts_at_once_one_owns_the_unit(self):
        starts = [self.begin(place) for place in (self.first, self.second)]
        answers = [(process.communicate(timeout=60), process.returncode) for process in starts]
        self.assertEqual(sorted(code == 0 for _, code in answers), [False, True], answers)
        ((out, _),) = [texts for texts, code in answers if code == 0]
        self.assertEqual([row["run"] for row in self.table()], [json.loads(out)["run_id"]])

    def test_a_run_without_a_sign_of_life_yields_to_the_next_start(self):
        _, old, _ = self.start(self.first)
        (row,) = self.table()
        self.rewrite([row | {"at": int(time.time()) - 7 * 24 * 3600}])
        code, new, err = self.start(self.second)
        self.assertEqual(code, 0, err)
        self.assertEqual([row["run"] for row in self.table()], [new["run_id"]])
        self.assertNotEqual(new["run_id"], old["run_id"])

    def test_a_remote_that_takes_no_entry_stops_no_start(self):
        transport = self.root / "transport"
        transport.write_text(transport.read_text().replace("exec git-receive-pack", "exit 1 #"))
        code, state, err = self.start(self.first)
        self.assertEqual(code, 0, err)
        self.assertIn("not entered in the table of owners", err)
        shutil.rmtree(self.hosted)
        code, _, err = self.start(self.second)
        self.assertEqual(code, 0, err)
        self.assertIn("not entered in the table of owners", err)


if __name__ == "__main__":
    unittest.main()
