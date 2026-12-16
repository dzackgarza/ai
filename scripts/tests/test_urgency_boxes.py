import json
from pathlib import Path
import subprocess
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "urgency-boxes"


def item(name, d=None, w=0, f=0, o=0, a=1):
    return {"id": name, "title": name, "d": d, "w": w, "f": f, "o": o, "a": a}


def boxes(items):
    with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as handle:
        json.dump(items, handle)
    out = subprocess.run([str(SCRIPT), handle.name], check=True, capture_output=True, text=True).stdout
    return {row["id"]: row["box"] for row in json.loads(out)}


class UrgencyBoxesTest(unittest.TestCase):
    def test_waiting_work_without_owner_access_goes_to_the_owner(self):
        self.assertEqual(boxes([item("x", w=1, a=0)])["x"], "owner")

    def test_waiting_work_an_agent_can_finish_is_dispatched(self):
        self.assertEqual(boxes([item("x", w=1, a=1)])["x"], "dispatch-now")

    def test_latent_defect_in_a_shared_workflow_is_backlog(self):
        self.assertEqual(boxes([item("x", f=24)])["x"], "agent-backlog")

    def test_a_date_next_month_is_not_urgent(self):
        self.assertEqual(boxes([item("x", d=31, f=24)])["x"], "agent-backlog")

    def test_a_date_this_month_without_weight_is_delegated(self):
        self.assertEqual(boxes([item("x", d=20, f=1)])["x"], "delegate")

    def test_an_isolated_item_with_no_waiting_and_no_outputs_drops(self):
        self.assertEqual(boxes([item("x", f=1, a=0)])["x"], "drop")


if __name__ == "__main__":
    unittest.main()
