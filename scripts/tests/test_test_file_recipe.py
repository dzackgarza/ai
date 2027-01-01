import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
FIXTURE = """import unittest


class StoreTest(unittest.TestCase):
    def test_opens(self):
        from pathlib import Path
        Path("opened").touch()

    def test_other(self):
        raise AssertionError("other ran")


if __name__ == "__main__":
    unittest.main()
"""


class TestFileRecipeTest(unittest.TestCase):
    def test_runs_the_case_that_the_push_check_names(self):
        with tempfile.TemporaryDirectory() as directory:
            project = Path(directory)
            subprocess.run(["git", "init", "-q"], cwd=project, check=True)
            (project / "justfile").write_bytes((REPOSITORY / "justfile").read_bytes())
            fixture = project / "test_store.py"
            fixture.write_text(FIXTURE)
            result = subprocess.run(
                ["just", "test-file", str(fixture), "StoreTest::test_opens"],
                cwd=project,
                env={**os.environ, "AI_REVIEW_CI_TEST_PYTHON": sys.executable},
                capture_output=True,
                text=True,
                timeout=60,
            )
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertTrue((project / "opened").is_file())
            self.assertIn("reported non-skipped cases 1;", result.stdout)


if __name__ == "__main__":
    unittest.main()
