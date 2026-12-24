import subprocess
import tempfile
import unittest
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
FIXTURE = """import unittest


class StoreTest(unittest.TestCase):
    def test_opens(self):
        print("opens ran")

    def test_other(self):
        raise AssertionError("other ran")


if __name__ == "__main__":
    unittest.main()
"""


class TestFileRecipeTest(unittest.TestCase):
    def test_runs_the_case_that_the_push_check_names(self):
        with tempfile.TemporaryDirectory() as directory:
            fixture = Path(directory) / "test_store.py"
            fixture.write_text(FIXTURE)
            result = subprocess.run(
                ["just", "test-file", str(fixture), "StoreTest::test_opens"],
                cwd=REPOSITORY,
                capture_output=True,
                text=True,
                timeout=60,
            )
        self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        self.assertIn("opens ran", result.stdout)
        self.assertIn("Ran 1 test", result.stderr)


if __name__ == "__main__":
    unittest.main()
