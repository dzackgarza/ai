import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import unittest


class OpenMathOrchestratorTest(unittest.TestCase):
    def setUp(self):
        home = Path(
            self.enterContext(
                tempfile.TemporaryDirectory(prefix="openmath-cycle-test-")
            )
        )
        shared = home / "ai"
        source = Path(__file__).resolve().parents[2]
        self.workspace = home / "project"
        (shared / "scripts").mkdir(parents=True)
        (shared / "spec-kit/workflows").mkdir(parents=True)
        self.runner = shared / "scripts/speckit-flow"
        for name in ("speckit-flow", "lean_statement.py", "lean_actions.py"):
            shutil.copy2(source / "scripts" / name, shared / "scripts" / name)
        shutil.copy2(
            source / "spec-kit/workflows/openmath-orchestrator.yml",
            shared / "spec-kit/workflows",
        )
        (self.workspace / ".specify/memory").mkdir(parents=True)
        (self.workspace / ".specify/memory/constitution.md").write_text(
            "Follow the approved task order.\n"
        )
        (self.workspace / ".specify/integration.json").write_text(
            json.dumps(
                {
                    "version": "1.4.4",
                    "integration_state_schema": 1,
                    "installed_integrations": ["claude"],
                    "integration_settings": {
                        "claude": {"script": "sh", "invoke_separator": "-"}
                    },
                    "integration": "claude",
                    "default_integration": "claude",
                }
            )
        )
        self.env = {
            **os.environ,
            "HOME": str(home),
            "GIT_CONFIG_GLOBAL": "/dev/null",
            "GIT_CONFIG_SYSTEM": "/dev/null",
            "SPECIFY_INIT_DIR": str(self.workspace),
        }
        self.command("git", "init", "-q", "-b", "main")

    def command(self, *args, ok=True):
        result = subprocess.run(
            list(map(str, args)),
            cwd=self.workspace,
            env=self.env,
            capture_output=True,
            text=True,
            timeout=60,
        )
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def advance(self, state, result):
        return json.loads(
            self.command(
                self.runner, "advance", state["run_id"], state["occurrence_id"], result
            ).stdout
        )

    def cycle(self, identity):
        started = json.loads(
            self.command(
                self.runner, "start", "--workflow", "openmath-orchestrator", identity
            ).stdout
        )
        self.assertEqual(started["current_step_id"], "agents", started)
        return self.advance(started, "none")

    def test_snapshot_includes_connected_projects_without_chats(self):
        source = Path(__file__).resolve().parents[1] / "openmath-lanes"
        provider = self.workspace / "openmath-status"
        repositories = {
            "dzackgarza/sage": ["chat-2fbb27da64"],
            "dzackgarza/sage-extensions": [],
            "dzackgarza/lattice-database": [],
            "dzackgarza/lean-cas-dsl": [],
            "dzackgarza/sage-indefinite-port": [],
        }
        projects = [
            {
                "project_name": repo.split("/")[1],
                "repository": {
                    "repository": repo,
                    "state": "active",
                    "operations": ["fetch", "push"],
                },
                "chats": chats,
            }
            for repo, chats in repositories.items()
        ]
        projects.append({"project_name": "default", "repository": None, "chats": []})
        status = [
            {
                "repository": projects[0]["repository"],
                "ref": {"session": repositories["dzackgarza/sage"][0]},
                "active_swarms": [],
                "live": True,
                "state": "Idle",
                "queue": [],
                "turn_model": "openmathos/moonshotai/kimi-k3.1-pro",
            }
        ]
        provider.write_text(
            "#!/usr/bin/env python3\nimport json, sys\nfrom pathlib import Path\n"
            f"projects = {projects!r}\nstatus = {status!r}\n"
            "args = sys.argv[1:]\n"
            "if args == ['github', 'list', '--json']:\n    print(json.dumps(projects))\n"
            "elif args == ['status', '--json']:\n    print(json.dumps(status))\n"
            "elif args[:2] == ['files', 'get'] and args[2] in [p['repository']['repository'] for p in projects if p['repository']]:\n"
            "    if args[2] == 'dzackgarza/sage' and args[3].endswith('/lanes.json'):\n"
            "        Path(args[5]).write_text(json.dumps({'.': []}))\n"
            "    else:\n        sys.exit('no such file or directory')\n"
            "else:\n    sys.exit(f'unexpected provider request {args}')\n"
        )
        provider.chmod(0o755)
        self.env["PATH"] = str(self.workspace) + os.pathsep + self.env["PATH"]
        snapshot = json.loads(self.command(source).stdout)
        self.assertEqual(set(snapshot), set(repositories))
        self.assertEqual(
            snapshot["dzackgarza/sage"]["chats"][0]["chat"], "chat-2fbb27da64"
        )
        self.assertEqual(snapshot["dzackgarza/sage"]["lanes"], {".": []})
        for repo, chats in repositories.items():
            if not chats:
                self.assertEqual(snapshot[repo]["chats"], [])
                self.assertIsNone(snapshot[repo]["lanes"])

    def test_low_disk_starts_the_disk_repair_and_then_drives_the_lanes(self):
        low = self.cycle("cycle:low-disk")
        self.assertEqual(low["current_step_id"], "capacity", low)
        low = self.advance(low, "low_disk")
        self.assertEqual(low["current_step_id"], "disk-repair", low)
        low = self.advance(low, "sent")
        self.assertIn("select-lane", low["current_step_id"], low)
        low = self.advance(low, "author_idle")
        self.assertIn("resume-author", low["current_step_id"], low)

    def test_a_cycle_with_capacity_starts_the_daily_disk_passes_then_selects_lanes_and_takes_no_blocker(
        self,
    ):
        full = self.advance(self.cycle("cycle:full"), "full")
        self.assertEqual(full["current_step_id"], "disk-repair", full)
        full = self.advance(full, "none")
        self.assertIn("select-lane", full["current_step_id"], full)
        refused = self.command(
            self.runner,
            "block",
            full["run_id"],
            full["occurrence_id"],
            "One lane failed.",
            ok=False,
        )
        self.assertIn(
            "A cycle has no blocker of its own", refused.stderr + refused.stdout
        )
        full = self.advance(full, "none_due")
        self.assertEqual(full["status"], "completed", full)

    def test_nonpaused_blockers_cannot_complete_on_none_due(self):
        cycle = self.advance(self.advance(self.cycle("cycle:ee2baefc"), "free"), "none")
        run = self.workspace / ".specify/workflows/runs" / cycle["run_id"]
        repository = "dzackgarza/research"
        issue = "https://github.com/dzackgarza/research/issues/797"
        holder = "chat-captured"
        blocked = "b5b62390"
        dependency = "Example.Dependency"
        owner = "statement-owner:deadbeef"
        operation = "Publish Example.Dependency for specs/001-boundary:T002"
        wait = {
            "kind": "dependency",
            "operation": operation,
            "evidence": owner + " has not published " + dependency,
        }
        (run / "openmath-lanes.json").write_text(
            json.dumps(
                {
                    repository: {
                        "chats": [
                            {
                                "chat": holder,
                                "ref": {"session": holder},
                                "state": "idle",
                                "queued": [],
                                "model": "openmathos/moonshotai/kimi-k3.1-pro",
                            }
                        ],
                        "lanes": {
                            "proof": [
                                {
                                    "run_id": blocked,
                                    "workflow": "research-task",
                                    "work_unit": "specs/001-boundary:T002",
                                    "tasks": "T002",
                                    "feature": "specs/001-boundary",
                                    "status": "paused",
                                    "step": "solve-mathematical-task",
                                    "updated": "2026-12-15T17:00:00+00:00",
                                    "holder": holder,
                                    "handed": 1,
                                    "block": owner + " must publish " + dependency,
                                    "state": "blocked",
                                }
                            ]
                        },
                        "bindings": {"proof": []},
                        "reclaim": None,
                        "disk": None,
                    }
                }
            )
        )
        (run / "allocations.json").write_text(
            json.dumps(
                {
                    repository: {
                        "state": "not_ready",
                        "issue": issue,
                        "reason": owner + " must publish " + dependency,
                        "held_by": [],
                    }
                }
            )
        )
        meter = {"rows": [{"provider": "captured-provider", "pct_used": 5.0}]}
        agents = [{"chat": "research/" + holder}]
        resources = {
            "disk": {"available_bytes": 128000000000, "total_bytes": 256000000000}
        }
        provider = self.workspace / "openmath-status"
        provider.write_text(
            "#!/usr/bin/env python3\nimport json, sys\n"
            "args = sys.argv[1:]\n"
            f"if args == ['meter']:\n    print(json.dumps({meter!r}))\n"
            f"elif args == ['vm', 'agents', '--json']:\n    print(json.dumps({agents!r}))\n"
            f"elif args == ['vm', 'resources', '--json']:\n    print(json.dumps({resources!r}))\n"
            "else:\n    sys.exit(64)\n"
        )
        provider.chmod(0o755)
        self.env["PATH"] = str(self.workspace) + os.pathsep + self.env["PATH"]
        cycle = self.advance(cycle, "none_due")
        if cycle["status"] == "paused" and cycle["current_step_id"].endswith("recover"):
            state = json.loads((run / "state.json").read_text())
            holds = state["step_results"]["inspect-holds"]["output"]["data"]["holds"]
            self.assertEqual(
                [(hold["run_id"], hold["holder"], hold["state"]) for hold in holds],
                [(blocked, holder, "blocked")],
            )
            (run / "returns.json").write_text(
                json.dumps(
                    {
                        blocked: {
                            "return": "turn-17",
                            "source": "The statement inventory has no " + dependency,
                            "consumer": "The proof of specs/001-boundary:T002",
                            "cause": "premise",
                            "owner": owner,
                            "action": operation,
                            "corrections": [],
                            "wait": wait,
                        }
                    }
                )
            )
            cycle = self.advance(cycle, "prepared")
            self.assertIn("dispatch", cycle["current_step_id"], cycle)
            (run / "receipts.json").write_text(json.dumps({}))
            result = self.command(
                self.runner,
                "advance",
                cycle["run_id"],
                cycle["occurrence_id"],
                "waiting",
                ok=False,
            )
            cycle = json.loads(result.stdout)
        self.assertEqual(cycle["status"], "failed", cycle)
        self.assertEqual(
            cycle["current_step_id"], "cycle-not-reconciled-failure", cycle
        )
        state = json.loads((run / "state.json").read_text())
        row = state["step_results"]["check-returns"]["output"]["data"][blocked]
        self.assertEqual(row["owner"], owner)
        self.assertEqual(row["wait"], wait)

    def test_a_broken_issue_tree_is_repaired_on_this_host_by_the_itree_maintenance_procedure(
        self,
    ):
        cycle = self.advance(self.advance(self.cycle("cycle:tree"), "free"), "none")
        cycle = self.advance(cycle, "tree_error")
        self.assertIn("repair-tree", cycle["current_step_id"], cycle)
        self.assertIn("itree help maintenance", cycle["gate"]["message"], cycle["gate"])
        self.assertIn("Send nothing to a chat", cycle["gate"]["message"], cycle["gate"])
        cycle = self.advance(cycle, "repaired")
        self.assertIn("select-lane", cycle["current_step_id"], cycle)

    def test_a_new_session_starting_a_cycle_replaces_the_open_cycle_and_reads_the_lanes_again(
        self,
    ):
        first = self.advance(self.cycle("openmath-cycle:20261210T103603Z"), "free")
        second = json.loads(
            self.command(
                self.runner,
                "start",
                "--workflow",
                "openmath-orchestrator",
                "openmath-cycle:20261210T104030Z",
            ).stdout
        )
        self.assertNotEqual(second["run_id"], first["run_id"], second)
        self.assertEqual(second["current_step_id"], "agents", second)
        followed = json.loads(self.command(self.runner, "next", first["run_id"]).stdout)
        self.assertEqual(followed["run_id"], second["run_id"], followed)


if __name__ == "__main__":
    unittest.main()
