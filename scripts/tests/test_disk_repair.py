import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class DiskRepairTest(unittest.TestCase):
    def setUp(self):
        top = Path(self.enterContext(tempfile.TemporaryDirectory(prefix="disk-repair-test-")))
        self.homes = top / "homes"
        home = self.homes / "p-own"
        shared = home / "ai"
        source = Path(__file__).resolve().parents[2]
        self.workspace = home / "repo"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        self.helper = shared / "spec-kit/workflows/disk.py"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        for name in ("disk-repair.yml", "disk.py"):
            shutil.copy2(source / "spec-kit/workflows" / name, shared / "spec-kit/workflows")
        (self.workspace / ".specify/memory").mkdir(parents=True)
        (self.workspace / ".specify/memory/constitution.md").write_text("Follow the approved task order.\n")
        (self.workspace / ".specify/integration.json").write_text(json.dumps({
            "version": "1.4.4", "integration_state_schema": 1,
            "installed_integrations": ["claude"],
            "integration_settings": {"claude": {"script": "sh", "invoke_separator": "-"}},
            "integration": "claude", "default_integration": "claude",
        }))
        (home / ".cache/image").mkdir(parents=True)
        (home / ".cache/image/rootfs").write_bytes(b"x" * 300_000)
        (self.homes / "p-other/.cache/image").mkdir(parents=True)
        (self.homes / "p-other/.cache/image/rootfs").write_bytes(b"x" * 300_000)
        (home / "notes").write_bytes(b"x" * 1_000)
        self.env = {
            **os.environ, "HOME": str(home), "GIT_CONFIG_GLOBAL": "/dev/null", "GIT_CONFIG_SYSTEM": "/dev/null",
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        self.command("git", "init", "-q", "-b", "main")

    def command(self, *args, ok=True):
        result = subprocess.run(list(map(str, args)), cwd=self.workspace, env=self.env, capture_output=True, text=True, timeout=60)
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def advance(self, state, result):
        return json.loads(self.command(self.runner, "advance", state["run_id"], state["occurrence_id"], result).stdout)

    def test_measure_lists_the_stores_of_every_project_home_and_floor_compares_the_free_space(self):
        measured = json.loads(self.command("python3", self.helper, "measure", 200_000).stdout)
        free = shutil.disk_usage(self.homes).free

        self.assertEqual(measured["root"], str(self.homes))
        self.assertEqual(measured["uid"], os.getuid())
        self.assertEqual(
            [store["path"] for store in measured["stores"]],
            [str(self.homes / path) for path in (
                "", "p-other", "p-other/.cache", "p-other/.cache/image", "p-own", "p-own/.cache", "p-own/.cache/image",
            )],
            measured,
        )
        self.assertTrue(all(store["bytes"] >= 300_000 and store["uid"] == os.getuid() for store in measured["stores"]), measured)
        self.assertEqual(json.loads(self.command("python3", self.helper, "floor", free // 2).stdout)["met"], "yes")
        self.assertEqual(json.loads(self.command("python3", self.helper, "floor", free * 2).stdout)["met"], "no")

    def test_a_repair_run_measures_then_walks_attribution_and_correction_and_ends_only_with_the_floor_free(self):
        state = json.loads(self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261209").stdout)
        record = self.workspace / ".specify/workflows/runs" / state["run_id"] / "state.json"

        self.assertIn("attribute", state["current_step_id"], state)
        measured = [result for step, result in json.loads(record.read_text())["step_results"].items() if "measure" in step.split(":")]
        self.assertEqual([result["output"]["data"]["root"] for result in measured], [str(self.homes)], measured)
        state = self.advance(state, "attributed")
        self.assertIn("correct", state["current_step_id"], state)
        state = self.advance(state, "corrected")
        if shutil.disk_usage(self.homes).free >= 20 << 30:
            self.assertEqual(state["status"], "completed", state)
        else:
            self.assertIn("attribute", state["current_step_id"], state)
            self.assertEqual(state["status"], "paused", state)

    def test_a_run_whose_disk_stays_under_the_floor_repeats_the_walk_and_fails_after_three_passes(self):
        definition = self.helper.parent / "disk-repair.yml"
        definition.write_text(definition.read_text().replace(f"floor {20 << 30}", f"floor {shutil.disk_usage(self.homes).total * 2}"))
        state = json.loads(self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261209").stdout)

        for _ in range(2):
            state = self.advance(self.advance(state, "attributed"), "corrected")
            self.assertIn("attribute", state["current_step_id"], state)
        state = self.advance(state, "attributed")
        failed = self.command(self.runner, "advance", state["run_id"], state["occurrence_id"], "corrected", ok=False)
        record = json.loads((self.workspace / ".specify/workflows/runs" / state["run_id"] / "state.json").read_text())
        self.assertEqual((record["status"], record["current_step_id"].split("/")[-1]), ("failed", "floor-not-met-failure"), failed.stdout + failed.stderr)
        self.assertEqual(len([step for step in record["step_results"] if "measure" in step.split(":")]), 3, record["step_results"].keys())

if __name__ == "__main__":
    unittest.main()
