import json
from pathlib import Path
import runpy
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[1] / "openmath-cycle-reap"


class OpenMathCycleReapTest(unittest.TestCase):
    def test_titleless_sessions_do_not_own_cycle_work(self):
        titleless = {"id": "titleless", "time": {"created": 1797167210844, "updated": 1797167212407, "busy": 1797167210938, "idle": 1797167212427}}
        busy = {"id": "busy", "title": "OpenMath cycle", "time": {"busy": 2, "idle": 1}}
        idle = {"id": "idle", "title": "OpenMath cycle", "time": {"busy": 1, "idle": 2}}
        unrelated = {"id": "unrelated", "title": "OpenMath cycle discussion", "time": {"busy": 2, "idle": 1}}
        automation = {"id": "active", "name": "active", "sessionID": "busy", "status": "paused"}
        for lookup in ("automation owner", "busy session"):
            with self.subTest(lookup=lookup), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                responses = {
                    "GET /api/experimental/automation": {"data": [automation]},
                    "GET /api/session/busy": {"data": busy},
                    "GET /api/session": {"data": [busy, idle, unrelated]},
                    "DELETE /api/experimental/automation/active": {"data": {}},
                    "POST /api/session/busy/interrupt": {"data": {}},
                }
                if lookup == "automation owner":
                    responses["GET /api/experimental/automation"]["data"].insert(0, {"id": "other", "name": "other", "sessionID": "titleless", "status": "paused"})
                    responses["GET /api/session/titleless"] = {"data": titleless}
                else:
                    responses["GET /api/session"]["data"].insert(0, titleless)
                (root / "responses.json").write_text(json.dumps(responses))
                cli = root / "opencode"
                cli.write_text(f'#!{sys.executable} -IS\n' + '''import json
from pathlib import Path
import sys
root = Path(__file__).parent
request = " ".join(sys.argv[2:])
with (root / "calls").open("a") as calls:
    calls.write(request + "\\n")
print(json.dumps(json.loads((root / "responses.json").read_text())[request]))
''')
                cli.chmod(0o755)
                main = runpy.run_path(str(SCRIPT))["main"]
                main.__globals__["OPENCODE"] = str(cli)
                main()
                calls = (root / "calls").read_text().splitlines()
                self.assertEqual([call for call in calls if not call.startswith("GET ")], ["DELETE /api/experimental/automation/active", "POST /api/session/busy/interrupt"])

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
            "GET /api/experimental/automation": (0, json.dumps({"data": automations}), ""),
            "GET /api/session/first": (0, json.dumps({"data": cycles[0]}), ""),
            "DELETE /api/experimental/automation/one": (0, "", ""),
            "GET /api/session/second": (0, json.dumps({"data": cycles[1]}), ""),
            "DELETE /api/experimental/automation/two": (0, "", ""),
            "GET /api/session": (0, json.dumps({"data": cycles}), ""),
            "POST /api/session/first/interrupt": (0, '{"data":{"interrupted":true}}', ""),
            "POST /api/session/second/interrupt": (0, '{"data":{"interrupted":true}}', ""),
        }
        ordered = list(requests)
        cases = (
            (None, None, None),
            (ordered[0], (0, "", ""), json.JSONDecodeError),
            (ordered[1], (0, "not JSON", ""), json.JSONDecodeError),
            (ordered[1], (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"), subprocess.CalledProcessError),
            (ordered[2], (1, '{"_tag":"AutomationNotFoundError"}', "HTTP 404 Not Found\n"), subprocess.CalledProcessError),
            (ordered[5], (0, "", ""), json.JSONDecodeError),
            (ordered[6], (0, "", ""), json.JSONDecodeError),
            (ordered[6], (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"), subprocess.CalledProcessError),
        )
        for failed_request, failed_response, error in cases:
            with self.subTest(request=failed_request, response=failed_response), tempfile.TemporaryDirectory() as directory:
                root = Path(directory)
                responses = dict(requests)
                if failed_request is not None:
                    responses[failed_request] = failed_response
                (root / "responses.json").write_text(json.dumps(responses))
                cli = root / "opencode"
                cli.write_text(f'#!{sys.executable} -IS\n' + '''import json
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
''')
                cli.chmod(0o755)
                main = runpy.run_path(str(SCRIPT))["main"]
                main.__globals__["OPENCODE"] = str(cli)
                if error is None:
                    main()
                    expected = ordered
                else:
                    with self.assertRaises(error):
                        main()
                    expected = ordered[:ordered.index(failed_request) + 1]
                self.assertEqual((root / "calls").read_text().splitlines(), expected)


if __name__ == "__main__":
    unittest.main()
