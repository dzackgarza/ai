"""`speckit-flow assign` reads the issue tree: its first open unit, or why the reader refused it."""

import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
RUNNER = REPOSITORY / "scripts/speckit-flow"


def issue(number, title, state="OPEN", children=()):
    return {
        "id": f"I_{number}", "number": number, "databaseId": number, "title": title, "state": state,
        "stateReason": None if state == "OPEN" else "COMPLETED", "body": "",
        "url": f"https://github.com/o/forest/issues/{number}", "milestone": None, "labels": {"nodes": []},
        "subIssues": {"totalCount": len(children), "nodes": [
            {"number": child, "repository": {"nameWithOwner": "o/forest"}} for child in children
        ]},
        "parent": None, "blockedBy": {"totalCount": 0, "nodes": []},
    }


class AssignTreeTest(unittest.TestCase):
    def assign(self, *issues):
        """Run the installed command on these issues; only GitHub is replaced."""
        place = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="assign-reader-")))
        page = {"data": {"repository": {"issues": {
            "pageInfo": {"hasNextPage": False, "endCursor": None}, "nodes": list(issues),
        }, "pullRequests": {"pageInfo": {"hasNextPage": False, "endCursor": None}, "nodes": []}}}}
        (place / "page.json").write_text(json.dumps(page))
        gh = place / "gh"
        gh.write_text(f"#!/bin/sh\ncat '{place / 'page.json'}'\n")
        gh.chmod(0o755)
        return subprocess.run(
            [str(RUNNER), "assign", "o/forest"], cwd=REPOSITORY, capture_output=True, text=True,
            env={**os.environ, "PATH": f"{place}{os.pathsep}{os.environ['PATH']}"},
        )

    def test_assign_prints_the_diagnostic_of_the_itree_reader(self):
        """The reader prints its diagnostics to stdout and exits 2."""
        result = self.assign(issue(1, "Ledger: forest"), issue(2, "An issue without a parent"))
        said = result.stdout + result.stderr
        self.assertNotEqual(result.returncode, 0, said)
        self.assertIn("E002", said)
        self.assertIn("#2  An issue without a parent", said)

    def test_a_closed_issue_after_an_open_one_does_not_stop_the_repository(self):
        result = self.assign(
            issue(1, "Ledger: forest", children=(2, 3)), issue(2, "Open unit"), issue(3, "Declined unit", "CLOSED"),
        )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("o/forest#2", json.loads(result.stdout)["command"])


if __name__ == "__main__":
    unittest.main()
