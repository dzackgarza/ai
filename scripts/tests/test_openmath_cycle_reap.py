import json
import runpy
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "openmath-cycle-reap"


def git(*argv: str, cwd: Path) -> str:
    return subprocess.run(
        ["git", "-c", "core.hooksPath=/dev/null", *argv], cwd=cwd, check=True, capture_output=True, text=True
    ).stdout.strip()


def ai_checkouts(root: Path) -> tuple[Path, Path]:
    """An origin with one commit and a clone of it standing in for the host ~/ai."""
    origin = root / "ai-origin"
    origin.mkdir()
    git("init", "-q", "-b", "main", cwd=origin)
    git("config", "user.email", "fixture@example.invalid", cwd=origin)
    git("config", "user.name", "fixture", cwd=origin)
    (origin / "graph.yml").write_text("version: 1\n")
    git("add", "graph.yml", cwd=origin)
    git("commit", "-q", "-m", "first", cwd=origin)
    clone = root / "ai"
    git("clone", "-q", str(origin), str(clone), cwd=root)
    git("config", "user.email", "fixture@example.invalid", cwd=clone)
    git("config", "user.name", "fixture", cwd=clone)
    return origin, clone


class OpenMathCycleReapTest(unittest.TestCase):
    def test_titleless_sessions_do_not_own_cycle_work(self):
        titleless = {
            "id": "titleless",
            "time": {
                "created": 1797167210844,
                "updated": 1797167212407,
                "busy": 1797167210938,
                "idle": 1797167212427,
            },
        }
        busy = {"id": "busy", "title": "OpenMath cycle", "time": {"busy": 2, "idle": 1}}
        idle = {"id": "idle", "title": "OpenMath cycle", "time": {"busy": 1, "idle": 2}}
        unrelated = {
            "id": "unrelated",
            "title": "OpenMath cycle discussion",
            "time": {"busy": 2, "idle": 1},
        }
        automation = {
            "id": "active",
            "name": "active",
            "sessionID": "busy",
            "status": "paused",
        }
        for lookup in ("automation owner", "busy session"):
            with (
                self.subTest(lookup=lookup),
                tempfile.TemporaryDirectory() as directory,
            ):
                root = Path(directory)
                responses = {
                    "GET /api/experimental/automation": {"data": [automation]},
                    "GET /api/session/busy": {"data": busy},
                    "GET /api/session": {"data": [busy, idle, unrelated]},
                    "DELETE /api/experimental/automation/active": {"data": {}},
                    "POST /api/session/busy/interrupt": {"data": {}},
                }
                if lookup == "automation owner":
                    responses["GET /api/experimental/automation"]["data"].insert(
                        0,
                        {
                            "id": "other",
                            "name": "other",
                            "sessionID": "titleless",
                            "status": "paused",
                        },
                    )
                    responses["GET /api/session/titleless"] = {"data": titleless}
                else:
                    responses["GET /api/session"]["data"].insert(0, titleless)
                (root / "responses.json").write_text(json.dumps(responses))
                cli = root / "opencode"
                cli.write_text(
                    f"#!{sys.executable} -IS\n"
                    + """import json
from pathlib import Path
import sys
root = Path(__file__).parent
request = " ".join(sys.argv[2:])
with (root / "calls").open("a") as calls:
    calls.write(request + "\\n")
print(json.dumps(json.loads((root / "responses.json").read_text())[request]))
"""
                )
                cli.chmod(0o755)
                main = runpy.run_path(str(SCRIPT))["main"]
                main.__globals__["OPENCODE"] = str(cli)
                main()
                calls = (root / "calls").read_text().splitlines()
                self.assertEqual(
                    [call for call in calls if not call.startswith("GET ")],
                    [
                        "DELETE /api/experimental/automation/active",
                        "POST /api/session/busy/interrupt",
                    ],
                )

    def test_empty_preflight_creates_no_session_or_cycle(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            state_dir = root / "preflight"
            calls = root / "calls.jsonl"
            snapshot_file = root / "snapshot.json"
            allocations_file = root / "allocations.json"
            empty_snapshot = {
                "dzackgarza/sage": {
                    "chats": [{"chat": "chat-a", "state": "idle", "queued": []}],
                    "lanes": {".": []},
                    "bindings": {".": []},
                }
            }
            empty_allocations = {
                "dzackgarza/sage": {"state": "not_ready", "reason": "no ready unit"}
            }
            lanes = root / "openmath-lanes"
            lanes.write_text(
                f"#!{sys.executable} -IS\n"
                "import json\n"
                f"snapshot = {str(snapshot_file)!r}\n"
                f"calls = {str(calls)!r}\n"
                "open(calls, 'a').write(json.dumps(['openmath-lanes']) + '\\n')\n"
                "print(open(snapshot).read())\n"
            )
            lanes.chmod(0o755)
            flow = root / "speckit-flow"
            flow.write_text(
                f"#!{sys.executable} -IS\n"
                "import json, sys\n"
                "from pathlib import Path\n"
                f"allocations = {str(allocations_file)!r}\n"
                f"calls = {str(calls)!r}\n"
                "open(calls, 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                "if target.exists():\n"
                "    sys.exit(f'{target} exists: this cycle has allocated its repositories.')\n"
                "target.write_text(open(allocations).read())\n"
            )
            flow.chmod(0o755)
            opencode = root / "opencode"
            opencode.write_text(
                f"#!{sys.executable} -IS\n"
                "import json, sys\n"
                f"calls = {str(calls)!r}\n"
                "open(calls, 'a').write(json.dumps(sys.argv[1:]) + '\\n')\n"
            )
            opencode.chmod(0o755)
            namespace = runpy.run_path(str(SCRIPT))
            namespace["wake"].__globals__["OPENCODE"] = str(opencode)
            snapshot_file.write_text(json.dumps(empty_snapshot))
            allocations_file.write_text(json.dumps(empty_allocations))
            _, ai = ai_checkouts(root)
            report = namespace["wake"](checkout, lanes, flow, state_dir, ai)
            self.assertEqual(
                (report.actionable, report.created_session, report.created_native_run),
                (False, False, False),
                report,
            )
            recorded = [json.loads(line) for line in calls.read_text().splitlines()]
            self.assertEqual(recorded[0], ["openmath-lanes"], recorded)
            self.assertEqual(recorded[1][:2], ["allocate", "--lanes"], recorded)
            self.assertEqual(len(recorded), 2, recorded)
            self.assertFalse(
                (checkout / ".specify/workflows/runs").exists(), list(root.rglob("*"))
            )
            self.assertTrue((state_dir / "openmath-lanes.json").is_file())
            self.assertTrue((state_dir / "allocations.json").is_file())
            actionable_snapshot = {
                "dzackgarza/sage": {
                    "chats": [{"chat": "chat-a", "state": "idle", "queued": []}],
                    "lanes": {".": [{"run_id": "abc12345", "state": "paused"}]},
                    "bindings": {".": []},
                }
            }
            ready_allocations = {
                "dzackgarza/sage": {"state": "ready", "feature": "specs/001-fixture"}
            }
            snapshot_file.write_text(json.dumps(actionable_snapshot))
            allocations_file.write_text(json.dumps(ready_allocations))
            calls.write_text("")
            report = namespace["wake"](checkout, lanes, flow, state_dir, ai)
            self.assertEqual(
                (report.actionable, report.created_session, report.created_native_run),
                (True, True, False),
                report,
            )
            recorded = [json.loads(line) for line in calls.read_text().splitlines()]
            self.assertEqual(recorded[0], ["openmath-lanes"], recorded)
            self.assertEqual(recorded[1][:2], ["allocate", "--lanes"], recorded)
            self.assertEqual(recorded[2][0], "run", recorded)
            self.assertIn("OpenMath cycle", recorded[2], recorded)
            self.assertEqual(len(recorded), 3, recorded)
            service = (
                SCRIPT.resolve().parents[1] / "dotfiles/systemd/openmath-cycle.service"
            ).read_text()
            self.assertLess(service.index("ExecStartPre="), service.index("ExecStart="))
            self.assertIn("openmath-cycle-reap wake", service, service)
            self.assertNotIn("opencode run", service, service)

    def test_wake_fast_forwards_the_ai_checkout_before_measuring(self):
        """A fix that lands on ai main reaches the graphs the next cycle reads.

        Native delivery leaves uncommitted copies of accepted files in the checkout. Copies that
        main already holds are set aside and the checkout fast-forwards; other agent edits stay.
        A checkout that cannot fast-forward without losing work is reported, and the cycle still
        measures and runs.
        """
        for case in ("behind", "delivered", "edited", "diverged"):
            with self.subTest(case=case), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                origin, ai = ai_checkouts(root)
                (origin / "graph.yml").write_text("version: 2\n")
                (origin / "reap.py").write_text("accepted\n")
                git("add", "graph.yml", "reap.py", cwd=origin)
                git("commit", "-q", "-m", "delivered repair", cwd=origin)
                (origin / "graph.yml").write_text("version: 3\n")
                git("commit", "-q", "-am", "later repair", cwd=origin)
                landed = git("rev-parse", "HEAD", cwd=origin)
                (ai / "notes.txt").write_text("unrelated agent edit\n")
                if case == "delivered":
                    (ai / "graph.yml").write_text("version: 2\n")
                    (ai / "reap.py").write_text("accepted\n")
                if case == "edited":
                    (ai / "graph.yml").write_text("version: 2 with local edit\n")
                if case == "diverged":
                    (ai / "local.txt").write_text("agent work\n")
                    git("add", "local.txt", cwd=ai)
                    git("commit", "-q", "-m", "local", cwd=ai)
                local = git("rev-parse", "HEAD", cwd=ai)
                before = (ai / "graph.yml").read_text()
                checkout = root / "openmath-status"
                checkout.mkdir()
                seen = root / "seen"
                snapshot_file = root / "snapshot.json"
                snapshot_file.write_text(
                    json.dumps({"dzackgarza/sage": {"lanes": {".": []}}})
                )
                lanes = root / "openmath-lanes"
                lanes.write_text(
                    f"#!{sys.executable} -IS\n"
                    "from pathlib import Path\n"
                    f"Path({str(seen)!r}).write_text(Path({str(ai / 'graph.yml')!r}).read_text())\n"
                    f"print(Path({str(snapshot_file)!r}).read_text())\n"
                )
                lanes.chmod(0o755)
                flow = root / "speckit-flow"
                flow.write_text(
                    f"#!{sys.executable} -IS\n"
                    "import json, sys\n"
                    "from pathlib import Path\n"
                    "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                    "target.write_text(json.dumps({'dzackgarza/sage': {'state': 'not_ready'}}))\n"
                )
                flow.chmod(0o755)
                namespace = runpy.run_path(str(SCRIPT))
                report = namespace["wake"](
                    checkout, lanes, flow, root / "preflight", ai
                )
                head = git("rev-parse", "HEAD", cwd=ai)
                if case in {"behind", "delivered"}:
                    self.assertEqual(head, landed)
                    self.assertEqual(seen.read_text(), "version: 3\n")
                    replaced = (
                        " replacing delivered copies of graph.yml, reap.py"
                        if case == "delivered"
                        else ""
                    )
                    self.assertEqual(
                        report.ai_sync,
                        f"updated {local[:12]}..{landed[:12]}{replaced}",
                    )
                    self.assertEqual(
                        git("status", "--porcelain", cwd=ai), "?? notes.txt"
                    )
                    self.assertEqual(git("stash", "list", cwd=ai), "")
                else:
                    self.assertEqual(head, local)
                    self.assertEqual(seen.read_text(), before)
                    self.assertEqual((ai / "graph.yml").read_text(), before)
                    self.assertTrue(
                        report.ai_sync.startswith(f"failed at {local[:12]}: "),
                        report.ai_sync,
                    )
                    self.assertEqual(git("stash", "list", cwd=ai), "")
                self.assertEqual(
                    (ai / "notes.txt").read_text(), "unrelated agent edit\n"
                )
                self.assertFalse(report.actionable, report)
        service = (
            SCRIPT.resolve().parents[1] / "dotfiles/systemd/openmath-cycle.service"
        ).read_text()
        self.assertIn(
            "/home/dzack/ai/scripts/openmath-cycle-reap wake", service, service
        )
        self.assertEqual(
            runpy.run_path(str(SCRIPT))["AI_CHECKOUT"], Path("/home/dzack/ai")
        )

    def test_mutation_response_contract(self):
        cycles = [
            {"id": name, "title": "OpenMath cycle", "time": {"busy": 2, "idle": 1}}
            for name in ("first", "second")
        ]
        automations = [
            {"id": name, "name": name, "sessionID": cycle["id"], "status": "paused"}
            for name, cycle in zip(("one", "two"), cycles)
        ]
        requests = {
            "GET /api/experimental/automation": (
                0,
                json.dumps({"data": automations}),
                "",
            ),
            "GET /api/session/first": (0, json.dumps({"data": cycles[0]}), ""),
            "DELETE /api/experimental/automation/one": (0, "", ""),
            "GET /api/session/second": (0, json.dumps({"data": cycles[1]}), ""),
            "DELETE /api/experimental/automation/two": (0, "", ""),
            "GET /api/session": (0, json.dumps({"data": cycles}), ""),
            "POST /api/session/first/interrupt": (
                0,
                '{"data":{"interrupted":true}}',
                "",
            ),
            "POST /api/session/second/interrupt": (
                0,
                '{"data":{"interrupted":true}}',
                "",
            ),
        }
        ordered = list(requests)
        cases = (
            (None, None, None),
            (ordered[0], (0, "", ""), json.JSONDecodeError),
            (ordered[1], (0, "not JSON", ""), json.JSONDecodeError),
            (
                ordered[1],
                (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"),
                subprocess.CalledProcessError,
            ),
            (
                ordered[2],
                (1, '{"_tag":"AutomationNotFoundError"}', "HTTP 404 Not Found\n"),
                subprocess.CalledProcessError,
            ),
            (ordered[5], (0, "", ""), json.JSONDecodeError),
            (ordered[6], (0, "", ""), json.JSONDecodeError),
            (
                ordered[6],
                (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"),
                subprocess.CalledProcessError,
            ),
        )
        for failed_request, failed_response, error in cases:
            with (
                self.subTest(request=failed_request, response=failed_response),
                tempfile.TemporaryDirectory() as directory,
            ):
                root = Path(directory)
                responses = dict(requests)
                if failed_request is not None:
                    responses[failed_request] = failed_response
                (root / "responses.json").write_text(json.dumps(responses))
                cli = root / "opencode"
                cli.write_text(
                    f"#!{sys.executable} -IS\n"
                    + """import json
from pathlib import Path
import sys
root = Path(__file__).parent
request = " ".join(sys.argv[2:])
with (root / "calls").open("a") as calls:
    calls.write(request + "\\n")
status, stdout, stderr = json.loads((root / "responses.json").read_text())[request]
sys.stdout.write(stdout)
sys.stderr.write(stderr)
sys.exit(status)
"""
                )
                cli.chmod(0o755)
                main = runpy.run_path(str(SCRIPT))["main"]
                main.__globals__["OPENCODE"] = str(cli)
                if error is None:
                    main()
                    expected = ordered
                else:
                    with self.assertRaises(error):
                        main()
                    expected = ordered[: ordered.index(failed_request) + 1]
                self.assertEqual((root / "calls").read_text().splitlines(), expected)


if __name__ == "__main__":
    unittest.main()
