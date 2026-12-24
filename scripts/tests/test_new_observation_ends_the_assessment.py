"""An accepted assessment counts only for the observation that it judged. Runs the built program, no agent."""
import json
import subprocess
import tempfile
import unittest
from pathlib import Path

from test_systemic_investigation import (
    commission, configuration, harness_owner, incident, investigation, observe, permission,
)


class NewObservationTest(unittest.TestCase):
    def test_a_new_observation_sets_the_old_assessment_aside(self):
        decision = observe(incident(), configuration(), permission("question"), harness_owner())
        with tempfile.TemporaryDirectory() as directory:
            run = Path(directory).resolve()
            subprocess.run(["git", "init", "-q", run], check=True)
            for name, record in (
                ("incident", incident()), ("configuration", configuration()),
                ("claim", permission("question")), ("owner", harness_owner()),
                ("commission-input", commission(decision, run)),
            ):
                (run / f"{name}.json").write_text(json.dumps(record))
            for number in (1, 2):
                judged = json.dumps({"kind": "accepted-independent-assessment", "review_run": f"review {number}"})
                (run / "assessment.json").write_text(judged)
                observed = investigation("observe", run)
                self.assertEqual(observed.returncode, 0, observed.stderr)
                self.assertFalse((run / "assessment.json").exists())
                self.assertEqual((run / f"assessment-{number}.json").read_text(), judged)
            sealed = investigation("seal", run)
            self.assertEqual(sealed.returncode, 0, sealed.stderr)


if __name__ == "__main__":
    unittest.main()
