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
        self.homes = top / "projects"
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
        (top / "home/.cache/image").mkdir(parents=True)
        (top / "home/.cache/image/rootfs").write_bytes(b"x" * 300_000)
        (home / "notes").write_bytes(b"x" * 1_000)
        top.chmod(0o311)
        self.addCleanup(top.chmod, 0o700)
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

    def test_measure_lists_the_stores_of_every_home_publishes_the_report_and_floor_compares_the_free_space(self):
        measured = json.loads(self.command("python3", self.helper, "measure", 200_000, 100).stdout)

        shared = self.homes.with_name("home")
        self.assertEqual(
            [store["path"] for store in measured["stores"]],
            [str(shared), str(shared / ".cache"), str(shared / ".cache/image"), *(str(self.homes / path) for path in (
                "", "p-other", "p-other/.cache", "p-other/.cache/image", "p-own", "p-own/.cache", "p-own/.cache/image",
            ))],
            measured,
        )
        self.assertEqual(measured["roots"], [str(self.homes), str(shared)])
        self.assertEqual((measured["copies"], measured["due"]), ([], "no"), measured)
        self.assertEqual(measured["uid"], os.getuid())
        self.assertTrue(all(store["bytes"] >= 300_000 and store["uid"] == os.getuid() for store in measured["stores"]), measured)
        self.assertEqual(json.loads((self.workspace / ".specify/workflows/disk.json").read_text()), measured)
        self.assertEqual(self.command("git", "check-ignore", ".specify/workflows/disk.json").stdout.strip(), ".specify/workflows/disk.json")
        usage = shutil.disk_usage(self.homes)
        used = 100 * usage.used / usage.total
        self.assertEqual(json.loads(self.command("python3", self.helper, "floor", int(used) + 1).stdout)["met"], "yes")
        self.assertEqual(json.loads(self.command("python3", self.helper, "floor", int(used) - 1).stdout)["met"], "no")

    def test_measure_names_each_copy_of_the_environment_in_a_project_home_and_not_the_shared_instance(self):
        for path in ("p-own/.elan/toolchains/v4", "p-other/.cache/sage-image/rootfs", "p-own/repo/.scratch/wt1/.lake/packages/mathlib",
                     "p-other/openmath-env/rootfs/repos/leaves/.lake/packages/mathlib", "p-other/openmath-env/rootfs/opt/elan"):
            (self.homes / path).mkdir(parents=True)
            (self.homes / path / "blob").write_bytes(b"x" * 50_000)

        measured = json.loads(self.command("python3", self.helper, "measure", 200_000, 100).stdout)

        self.assertEqual(
            [(copy["path"], copy["bytes"] >= 50_000, copy["uid"]) for copy in measured["copies"]],
            [(str(self.homes / path), True, os.getuid()) for path in ("p-other/.cache/sage-image", "p-own/.elan", "p-own/repo/.scratch/wt1/.lake/packages")],
            measured,
        )
        self.assertEqual(measured["due"], "yes", measured)

    def test_floor_publishes_without_refreshing_the_shared_measurement_and_continuation_is_inventory_only(self):
        epoch = "vm-disk:20261212T1218"
        self.env.update(WORK_UNIT=epoch, RUN_ID="899be072")
        measured = json.loads(self.command("python3", self.helper, "measure", 200_000, 0).stdout)
        self.assertEqual(measured["sample_id"], epoch)
        self.assertEqual(measured["incident_id"], "899be072")
        self.assertEqual(measured["kind"], "capacity")
        self.assertTrue(all({"device", "inode"} <= store.keys() for store in measured["stores"]))
        self.assertIsInstance(measured["unreadable_paths"], list)
        floor = json.loads(self.command("python3", self.helper, "floor", 0).stdout)
        published = json.loads((self.workspace / ".specify/workflows/disk.json").read_text())
        self.assertEqual(published["time"], measured["time"])
        self.assertEqual(published["sample_id"], epoch)
        self.assertEqual(published["floor"], floor)
        self.env.update(WORK_UNIT=f"{epoch}:inspect:899be072:{measured['time']}", RUN_ID="continuation")
        observed = json.loads(self.command("python3", self.helper, "measure", 200_000, 80).stdout)
        self.assertEqual((observed["sample_id"], observed["incident_id"], observed["time"], observed["kind"]), (epoch, "899be072", measured["time"], "inventory"))
        self.assertNotIn("used_percent", observed)
        self.assertNotIn("free_gib", observed)
        self.assertIn("inspected_at", observed)

    def test_floor_reconciles_removed_and_replaced_owned_stores_in_the_same_epoch(self):
        home = self.homes / "p-own"
        removed = home / ".elan"
        replaced = home / ".cache/sage-image"
        for path in (removed, replaced):
            path.mkdir(parents=True)
            (path / "blob").write_bytes(b"x" * 50000)
        self.env.update(WORK_UNIT="vm-disk:20261212T1218", RUN_ID="899be072")
        measured = json.loads(self.command("python3", self.helper, "measure", 20000, 0).stdout)
        prior = {copy["path"]: copy for copy in measured["copies"]}
        removed.rename(home / "retired-elan")
        replaced.rename(home / "retired-image")
        replaced.mkdir()
        (replaced / "blob").write_bytes(b"y" * 100000)
        self.command("python3", self.helper, "floor", 70)
        published = json.loads((self.workspace / ".specify/workflows/disk.json").read_text())
        copies = {copy["path"]: copy for copy in published["copies"]}
        self.assertEqual(published["sample_id"], measured["sample_id"])
        self.assertEqual(published["time"], measured["time"])
        self.assertNotIn(str(removed), copies)
        self.assertNotEqual(copies[str(replaced)]["inode"], prior[str(replaced)]["inode"])
        self.assertEqual(copies[str(replaced)]["inode"], replaced.stat().st_ino)
        self.assertGreaterEqual(copies[str(replaced)]["bytes"], 100000)

    def test_original_owner_can_refresh_legacy_inventory_without_losing_capacity_sample(self):
        epoch = "vm-disk:20261212T1218"
        self.env.update(WORK_UNIT=epoch, RUN_ID="899be072")
        measured = json.loads(self.command("python3", self.helper, "measure", 200000, 0).stdout)
        # 899be072 predates the epoch/observer schema. Its existing capacity
        # report must survive a same-owner inventory-only continuation.
        legacy = {key: value for key, value in measured.items() if key not in (
            "kind", "sample_id", "incident_id", "inspected_at", "unreadable_paths", "home")}
        path = self.workspace / ".specify/workflows/disk.json"
        path.write_text(json.dumps(legacy))
        self.env.update(WORK_UNIT=f"{epoch}:inspect:899be072:{measured['time']}")
        observed = json.loads(self.command("python3", self.helper, "measure", 200000, 80).stdout)
        self.assertEqual(observed["kind"], "capacity")
        self.assertEqual((observed["sample_id"], observed["incident_id"]), (epoch, "899be072"))
        for key in ("time", "free_gib", "used_gib", "used_percent", "due"):
            self.assertEqual(observed[key], measured[key])
        self.assertIn("unreadable_paths", observed)
        self.assertEqual(json.loads(path.read_text()), observed)

    def walk(self, target):
        definition = self.helper.parent / "disk-repair.yml"
        definition.write_text(definition.read_text().replace("floor 70", f"floor {target}").replace("1073741824 80", "1073741824 0"))
        state = json.loads(self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261210T0000").stdout)
        record = self.workspace / ".specify/workflows/runs" / state["run_id"] / "state.json"
        self.assertEqual(state["current_step_id"], "attribute", state)
        self.assertEqual(json.loads(record.read_text())["step_results"]["measure"]["output"]["data"]["roots"][0], str(self.homes))
        state = self.advance(state, "attributed")
        self.assertEqual(state["current_step_id"], "correct", state)
        finished = self.command(self.runner, "advance", state["run_id"], state["occurrence_id"], "corrected", ok=False)
        return json.loads(record.read_text()), finished

    def test_a_daily_pass_with_the_disk_under_its_trigger_and_no_copy_completes_after_its_measurement(self):
        definition = self.helper.parent / "disk-repair.yml"
        definition.write_text(definition.read_text().replace("1073741824 80", "1073741824 100"))

        state = json.loads(self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261210T0900").stdout)

        record = json.loads((self.workspace / ".specify/workflows/runs" / state["run_id"] / "state.json").read_text())
        self.assertEqual((record["status"], record["step_results"]["measure"]["output"]["data"]["due"]), ("completed", "no"), state)
        self.assertNotIn("attribute", record["step_results"], record["step_results"].keys())

    def test_a_pass_that_brings_the_disk_under_its_target_completes(self):
        record, finished = self.walk(100)

        self.assertEqual(record["status"], "completed", finished.stdout + finished.stderr)

    def test_a_pass_that_leaves_the_disk_over_its_target_fails_and_names_the_cause(self):
        record, finished = self.walk(0)

        self.assertEqual((record["status"], record["current_step_id"]), ("failed", "floor-not-met-failure"), finished.stdout + finished.stderr)
        self.assertIn("names the owner of each store that remains", record["step_results"]["floor-not-met-failure"]["output"]["stderr"], record["step_results"]["floor-not-met-failure"])

    def test_a_run_that_ends_at_a_designed_failure_step_is_exhausted_in_the_lane_index(self):
        record, _ = self.walk(0)

        lanes = json.loads(self.command(self.runner, "lanes").stdout)
        self.assertEqual([(entry["run_id"], entry["state"], entry["step"]) for entry in lanes["."]],
                         [(record["run_id"], "exhausted", "floor-not-met-failure")], lanes)

    def test_a_new_pass_supersedes_a_repair_run_that_stopped(self):
        definition = self.helper.parent / "disk-repair.yml"
        definition.write_text(definition.read_text().replace("1073741824 80", "1073741824 0"))
        old = json.loads(self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261209").stdout)

        new = self.command(self.runner, "start", "--workflow", "disk-repair", "--supersede", old["run_id"], "vm-disk:20261210", ok=False)

        self.assertEqual(new.returncode, 0, new.stdout + new.stderr)
        self.assertEqual(json.loads(new.stdout)["current_step_id"], "attribute", new.stdout)
        lanes = json.loads(self.command(self.runner, "lanes").stdout)
        self.assertEqual([entry["run_id"] for entry in lanes["."]], [json.loads(new.stdout)["run_id"]], lanes)

    def test_a_run_that_fails_again_at_the_same_step_after_two_resumes_is_stuck_in_the_lane_index(self):
        definition = self.helper.parent / "disk-repair.yml"
        definition.write_text(definition.read_text().replace('disk.py" measure 1073741824 80', 'disk.py" no-such-operation'))
        started = self.command(self.runner, "start", "--workflow", "disk-repair", "vm-disk:20261210T0900", ok=False)
        run_id = json.loads((self.workspace / ".specify/workflows/runs").joinpath(next(p.name for p in (self.workspace / ".specify/workflows/runs").iterdir()), "state.json").read_text())["run_id"]
        states = []
        for _ in range(3):
            states.append(next(entry["state"] for entry in json.loads(self.command(self.runner, "lanes").stdout)["."]))
            self.command(self.runner, "resume", run_id, ok=False)
        states.append(next(entry["state"] for entry in json.loads(self.command(self.runner, "lanes").stdout)["."]))

        self.assertNotEqual(started.returncode, 0, started.stdout)
        self.assertEqual(states, ["failed", "failed", "stuck", "stuck"])

if __name__ == "__main__":
    unittest.main()
