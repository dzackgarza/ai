import json
from pathlib import Path
import runpy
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


if __name__ == "__main__":
    unittest.main()
