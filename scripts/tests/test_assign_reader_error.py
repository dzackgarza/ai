"""`speckit-flow assign` prints why the itree reader refused a repository."""

import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
RUNNER = REPOSITORY / "scripts/speckit-flow"


def issue(number, title):
    return {
        "id": f"I_{number}", "number": number, "databaseId": number, "title": title, "state": "OPEN",
        "stateReason": None, "body": "", "url": f"https://github.com/o/forest/issues/{number}", "milestone": None,
        "labels": {"nodes": []}, "subIssues": {"totalCount": 0, "nodes": []}, "parent": None,
        "blockedBy": {"totalCount": 0, "nodes": []},
    }


class AssignReaderErrorTest(unittest.TestCase):
    def test_assign_prints_the_diagnostic_of_the_itree_reader(self):
        """The reader prints its diagnostics to stdout and exits 2; only GitHub is replaced here."""
        place = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="assign-reader-")))
        page = {"data": {"repository": {"issues": {
            "pageInfo": {"hasNextPage": False, "endCursor": None},
            "nodes": [issue(1, "Ledger: forest"), issue(2, "An issue without a parent")],
        }}}}
        (place / "page.json").write_text(json.dumps(page))
        gh = place / "gh"
        gh.write_text(f"#!/bin/sh\ncat '{place / 'page.json'}'\n")
        gh.chmod(0o755)
        result = subprocess.run(
            [str(RUNNER), "assign", "o/forest"], cwd=REPOSITORY, capture_output=True, text=True,
            env={**os.environ, "PATH": f"{place}{os.pathsep}{os.environ['PATH']}"},
        )
        said = result.stdout + result.stderr
        self.assertNotEqual(result.returncode, 0, said)
        self.assertIn("E002", said)
        self.assertIn("#2  An issue without a parent", said)


if __name__ == "__main__":
    unittest.main()
