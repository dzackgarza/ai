import hashlib
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

HELPER = Path(__file__).resolve().parents[2] / "spec-kit/workflows/research-review.py"
RUN = "abc123"
STATEMENT = "Every even unimodular lattice of signature (0, 8) is isometric to E8."


class PremiseCheckTest(unittest.TestCase):
    def check(self, premise):
        with tempfile.TemporaryDirectory() as directory:
            repository = Path(directory)
            subprocess.run(["git", "init", "-q", "."], cwd=repository, check=True)
            (repository / ".gitignore").write_text(".specify/workflows/\n")
            (repository / "source.md").write_text("Theorem 2.1 (p. 54).\n" + STATEMENT.replace(" is ", "\nis ") + "\n")
            (repository / "ranks.txt").write_text("8 16 24\n")
            run = repository / ".specify/workflows/runs" / RUN
            run.mkdir(parents=True)
            record = json.dumps({"premises": [{"hypothesis": "h_unique", **premise}]}).encode()
            (run / "premises.json").write_bytes(record)
            result = subprocess.run(
                [sys.executable, str(HELPER), "premises", RUN],
                cwd=repository, capture_output=True, text=True, timeout=30,
            )
            return result, hashlib.sha256(record).hexdigest()

    def citation(self, quote):
        return self.check({"basis": "citation", "source": "source.md", "locator": "Theorem 2.1, p. 54", "quote": quote})

    def certificate(self, sha256):
        return self.check({"basis": "certificate", "command": ["cat", "ranks.txt"], "sha256": sha256})

    def test_quote_that_stands_in_the_cited_source_is_accepted(self):
        result, sha256 = self.citation(STATEMENT)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"premises": 1, "sha256": sha256})

    def test_quote_that_the_source_does_not_hold_is_rejected(self):
        result, _ = self.citation(STATEMENT.replace("(0, 8)", "(0, 16)"))
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("The quoted statement is not in the cited source at Theorem 2.1, p. 54", result.stderr)

    def test_certificate_that_reproduces_is_accepted(self):
        result, sha256 = self.certificate(hashlib.sha256(b"8 16 24\n").hexdigest())
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(json.loads(result.stdout), {"premises": 1, "sha256": sha256})

    def test_certificate_whose_command_gives_another_result_is_rejected(self):
        result, _ = self.certificate(hashlib.sha256(b"8 16\n").hexdigest())
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("The certificate does not reproduce for h_unique", result.stderr)


if __name__ == "__main__":
    unittest.main()
