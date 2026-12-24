import hashlib
import json
import os
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

SOURCE = Path(__file__).resolve().parents[2]
FLOW = SOURCE / "spec-kit/workflows/formal/.lake/build/bin/flow"


class CoordinateChecksTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="coordinate-checks-test-"))).resolve()
        self.project = self.home / "project"
        self.runs = self.project / ".specify/workflows/runs"
        self.definitions = self.home / "ai/spec-kit/workflows"
        self.definitions.mkdir(parents=True)
        shutil.copy2(SOURCE / "spec-kit/workflows/disk-repair.yml", self.definitions)
        self.env = {**os.environ, "HOME": str(self.home)}

    def state(self, run, **fields):
        directory = self.runs / run
        directory.mkdir(parents=True, exist_ok=True)
        record = {"run_id": run, "created_at": "2020-01-01T00:00:00+00:00", "inputs": {}, "step_results": {}, **fields}
        (directory / "state.json").write_text(json.dumps(record))
        return directory

    def coordinate(self, *arguments):
        return subprocess.run(
            [str(FLOW), "coordinate", *arguments], cwd=self.project, env=self.env, capture_output=True, text=True,
        )

    def designed(self, digest, evaluated="complete"):
        installed = {"status": "completed", "output": {"data": {"name": "disk-repair", "sha256": digest}}}
        self.state("dddd", workflow_id="workflow-design", status="completed",
                   step_results={"installed": installed, "evaluate": {"output": {"choice": evaluated}}})
        (self.state("cccc") / "work.md").write_text("Design: dddd\n")
        return self.coordinate("usable", "cccc")

    def test_a_designed_workflow_is_usable_while_its_installed_file_is_unchanged(self):
        digest = hashlib.sha256((self.definitions / "disk-repair.yml").read_bytes()).hexdigest()
        used = self.designed(digest)
        self.assertEqual(used.returncode, 0, used.stderr)
        self.assertEqual(json.loads(used.stdout), {"name": "disk-repair", "sha256": digest})
        changed = self.designed("0" * 64)
        self.assertNotEqual(changed.returncode, 0, changed.stdout)
        self.assertIn("The installed workflow changed", changed.stderr)
        revised = self.designed(digest, "revise")
        self.assertNotEqual(revised.returncode, 0, revised.stdout)
        self.assertIn("its last evaluation has to be complete", revised.stderr)

    def pending(self):
        capacity = {"status": "completed", "output": {"data": {"open": {"fixture/project": "not ready"}}}}
        return self.state("cccc", workflow_id="coordinate-workstream", status="running", step_results={"check-capacity": capacity})

    def test_two_wakes_with_the_same_unmet_outcome_select_the_design_route(self):
        def wake(run, hour, holds, **steps):
            data = {"check-capacity": {"status": "completed", "output": {"data": {"open": {"14bb1eab": holds}}}}}
            self.state(run, workflow_id="coordinate-workstream", status="completed",
                       created_at=f"2026-12-20T{hour:02d}:00:00+00:00",
                       inputs={"work_unit": f"fleet:{run}"}, step_results={**data, **steps})

        def stuck():
            done = self.coordinate("outcome", "cccc")
            self.assertEqual(done.returncode, 0, done.stderr)
            return json.loads(done.stdout)

        self.state("cccc", workflow_id="coordinate-workstream", inputs={"work_unit": "fleet:now"})
        self.assertFalse(stuck()["stuck"])
        wake("aaaa", 1, "blocked")
        self.assertFalse(stuck()["stuck"])
        wake("bbbb", 2, "blocked")
        found = stuck()
        self.assertEqual((found["stuck"], found["keys"]), (True, ["14bb1eab"]))
        self.assertIn("workflow-design route", found["report"])
        wake("dddd", 3, "running")
        self.assertFalse(stuck()["stuck"])
        wake("eeee", 4, "running", **{"use-workflow": {"status": "completed"}})
        self.assertFalse(stuck()["stuck"])

    def test_two_unfulfilled_wakes_without_a_new_result_are_stuck(self):
        def wake(run, hour, *lines, status="failed"):
            directory = self.state(run, workflow_id="coordinate-workstream", status=status,
                                   created_at=f"2026-12-20T{hour:02d}:00:00+00:00", inputs={"work_unit": f"fleet:{run}"})
            (directory / "work.md").write_text("still stuck\n" + "".join(line + "\n" for line in lines))

        def keys():
            done = self.coordinate("outcome", "cccc")
            self.assertEqual(done.returncode, 0, done.stderr)
            return json.loads(done.stdout)["keys"]

        owner = self.state("eeee", workflow_id="research-task", status="completed")
        proof = f"Evidence run {owner}/state.json"
        self.state("cccc", workflow_id="coordinate-workstream", inputs={"work_unit": "fleet:now"})
        wake("aaaa", 1)
        self.assertEqual(keys(), [])
        wake("bbbb", 2, f"Evidence run {self.runs}/absent/state.json")
        self.assertEqual(keys(), ["result"])
        wake("ffff", 3, proof)
        self.assertEqual(keys(), [])
        wake("abab", 4, proof)
        self.assertEqual(keys(), ["result"])
        log = owner / "result.log"
        log.write_text("advanced\n")
        note = self.home / "note.txt"
        note.write_text("still stuck\n")
        wake("adad", 5, f"Recovery key {note}", f"Recovery key {self.runs}/adad/work.md")
        self.assertEqual(keys(), ["result"])
        wake("aeae", 6, f"Recovery key {log}")
        self.assertEqual(keys(), [])
        wake("afaf", 7, status="running")
        self.assertEqual(keys(), [])
        wake("acac", 8, status="completed")
        self.assertEqual(keys(), [])

    def test_every_wake_reads_the_monitor_on_the_newest_lane_record(self):
        cycles = self.home / "gitclones/openmath-status/.specify/workflows/runs"
        for index, status in enumerate(("completed", "failed")):
            cycle = cycles / f"0000000{index}"
            cycle.mkdir(parents=True)
            held = {"run_id": f"aaaa000{index}", "state": "blocked", "updated": "2026-12-01T00:00:00+00:00",
                    "work_unit": "a:T001", "workflow": "research-task", "step": "execute-task"}
            (cycle / "openmath-lanes.json").write_text(json.dumps({"o/p": {"lanes": {".": [held]}}}))
            (cycle / "state.json").write_text(json.dumps({
                "run_id": cycle.name, "workflow_id": "openmath-orchestrator", "status": status,
                "created_at": f"2026-12-20T0{index}:00:00+00:00", "updated_at": f"2026-12-20T0{index}:00:00+00:00"}))
        (self.state("cccc", workflow_id="coordinate-workstream", inputs={"work_unit": "portfolio:w"}) / "request.md").write_text("Other work\n")
        done = self.coordinate("capacity", "cccc")
        self.assertEqual(done.returncode, 0, done.stderr)
        found = json.loads(done.stdout)
        self.assertFalse(found["pending"])
        self.assertEqual([(hold["property"], hold["run"]) for hold in found["monitor"]], [("dead_hold", "aaaa0001")])
        self.assertIn("dead_hold o/p run aaaa0001", found["focus"])

    def test_uptake_needs_a_recovery_line_for_an_open_key(self):
        (self.pending() / "work.md").write_text("No link.\n")
        checked = self.coordinate("uptake", "cccc")
        self.assertNotEqual(checked.returncode, 0, checked.stdout)
        self.assertIn("Bind the affected key to observed owner execution", checked.stderr)

    def test_uptake_accepts_a_moved_owner_run_once(self):
        run = self.pending()
        owner = self.state(
            "eeee", workflow_id="owner-sdd", status="running", current_step_index=2, current_step_id="execute",
        )
        (run / "work.md").write_text(f"Recovery fixture/project {owner / 'state.json'}\n")
        first = self.coordinate("uptake", "cccc")
        self.assertEqual(first.returncode, 0, first.stderr)
        record = json.loads(first.stdout)["fixture/project"]
        self.assertEqual((record["owner"], record["seen"]), (str(owner), [record["digest"]]))
        state = json.loads((run / "state.json").read_text())
        state["step_results"]["check-uptake"] = {"status": "completed", "output": {"data": json.loads(first.stdout)}}
        (run / "state.json").write_text(json.dumps(state))
        again = self.coordinate("uptake", "cccc")
        self.assertNotEqual(again.returncode, 0, again.stdout)
        self.assertIn("Unchanged repair for fixture/project", again.stderr)

    def test_a_coordination_run_is_not_owner_evidence(self):
        run = self.pending()
        other = self.state("ffff", workflow_id="coordinate-workstream", status="running", current_step_index=2)
        (run / "work.md").write_text(f"Recovery fixture/project {other / 'state.json'}\n")
        checked = self.coordinate("uptake", "cccc")
        self.assertNotEqual(checked.returncode, 0, checked.stdout)
        self.assertIn("Trace the actual repair execution for fixture/project", checked.stderr)


if __name__ == "__main__":
    unittest.main()
