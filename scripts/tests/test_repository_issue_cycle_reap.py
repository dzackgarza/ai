import json
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

SCRIPTS = Path(__file__).resolve().parents[1]
REAPER = SCRIPTS / "repository-issue-cycle-reap"
FLOW = SCRIPTS.parent / "spec-kit/workflows/formal/.lake/build/bin/flow"
REPOSITORY = "dzackgarza/ai"
ROOT = "ses_root000000001"
HOLDER = "ses_holder000000001"
OTHER = "ses_other000000001"
RUN = "abc123"
ADVANCE_ARGV = ("speckit-flow", "advance", RUN, "execute", "execute")
READS = [
    "GET /api/session",
    "GET /api/session/active",
    "GET /api/experimental/job",
    "GET /api/experimental/automation",
    f"GET /api/session/{HOLDER}",
    f"GET /api/session/{HOLDER}/message",
]


def now_ms():
    return int(time.time() * 1000)


def envelope(data):
    return json.dumps({"data": data})


def session_record(session_id, parent=None, title=None, agent=None, directory="", idle=False):
    time_field = {"created": 1000, "updated": 2000, "busy": 1500}
    if idle:
        time_field["idle"] = 1900
    record = {
        "id": session_id,
        "agent": agent,
        "location": {"directory": directory},
        "time": time_field,
    }
    if parent is not None:
        record["parentID"] = parent
    if title is not None:
        record["title"] = title
    return record


def tool_part(name, input_field, status="completed", shell_id=None):
    state = {"status": status, "input": input_field}
    if shell_id is not None:
        state["metadata"] = {"shellID": shell_id}
    return {"type": "tool", "name": name, "state": state}


def messages(parts):
    return [{"id": "msg_fixture1", "content": parts, "time": {"created": 1100}}]


def orientation_parts():
    return [
        tool_part("shell", {"command": "tree -a -L 3 -I .git"}),
        tool_part("read", {"path": "AGENTS.md"}),
        tool_part("read", {"path": "scripts/native_operations.py"}),
        tool_part("edit", {"path": "scripts/native_operations.py"}),
    ]


def fixture_messages(kind):
    parts = orientation_parts()
    if kind == "compliant":
        parts.append(
            tool_part(
                "shell",
                {"command": " ".join(ADVANCE_ARGV)},
                status="running",
                shell_id="sh_advance1",
            )
        )
    elif kind == "continued":
        parts.append(tool_part("read", {"path": "docs/unrelated.md"}))
        parts.append(
            tool_part(
                "shell",
                {"command": "echo unrelated"},
                status="running",
                shell_id="sh_echo1",
            )
        )
    elif kind == "wrong":
        parts.append(
            tool_part(
                "shell",
                {"command": f"speckit-flow advance {RUN} execute wrong-option"},
                status="running",
                shell_id="sh_wrong1",
            )
        )
    return messages(parts)


class FixtureHandler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        return None

    def handle_request(self, method):
        key = f"{method} {self.path}"
        self.server.calls.append(key)
        status, body = self.server.routes.get(key, (404, envelope({"error": "no fixture route"})))
        encoded = body.encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(encoded)))
        self.end_headers()
        self.wfile.write(encoded)

    def do_GET(self):
        self.handle_request("GET")

    def do_POST(self):
        self.handle_request("POST")

    def do_DELETE(self):
        self.handle_request("DELETE")


def write_run(checkout):
    run_directory = checkout / ".specify" / "workflows" / "runs" / RUN
    run_directory.mkdir(parents=True)
    subprocess.run(
        [str(FLOW), "occurrence", "persist", str(run_directory / "operation-contract.json")],
        input=json.dumps(
            {
                "kind": "initial-implementation",
                "work_type": "owner-sdd",
                "run": RUN,
                "occurrence": "execute",
                "holder": HOLDER,
                "checkout": str(checkout),
                "orientation": {
                    "receipt": f".specify/workflows/runs/{RUN}/work.md",
                    "layout_inspected": True,
                    "governing_documents_read": True,
                    "markdown_paths_scanned": True,
                    "unfamiliar_files_opened": True,
                    "relevant_documents_read": True,
                },
                "owner_surface": "scripts",
                "assigned_paths": ["scripts/native_operations.py"],
                "advance": {
                    "argv": list(ADVANCE_ARGV),
                    "expected_result": "execute",
                    "result_log": f".specify/workflows/runs/{RUN}/state.json",
                    "bound": {"seconds": 60, "source": "focused-default"},
                },
                "commission_sha256": "a" * 64,
                "recovery": {"kind": "next", "run": RUN},
            }
        )
        + "\n",
        text=True,
        capture_output=True,
        check=True,
    )
    (run_directory / "holder").write_text(HOLDER + "\n", encoding="utf-8")
    return run_directory / "operation-contract.json"


def job_record(job_id, started):
    return {
        "id": job_id,
        "sessionID": HOLDER,
        "kind": "shell",
        "status": "running",
        "time": {"started": started},
    }


def base_routes(checkout, kind, jobs, active):
    sessions = [
        session_record(
            ROOT,
            title=f"Repository issue cycle: {REPOSITORY}",
            agent="orchestrator",
            directory=str(checkout),
        ),
        session_record(
            HOLDER,
            parent=ROOT,
            title="Implement T005",
            agent="general",
            directory=str(checkout),
            idle=kind == "idle",
        ),
        session_record(OTHER, title=None, agent="general", directory=str(checkout)),
    ]
    automations = [
        {"id": "aut_owned1", "sessionID": HOLDER, "status": "paused"},
        {"id": "aut_done1", "sessionID": HOLDER, "status": "done"},
        {"id": "aut_root1", "sessionID": ROOT, "status": "paused"},
        {"id": "aut_other1", "sessionID": OTHER, "status": "paused"},
    ]
    return {
        "GET /api/session": (200, envelope(sessions)),
        f"GET /api/session/{HOLDER}": (200, envelope(sessions[1])),
        f"GET /api/session/{HOLDER}/message": (200, envelope(fixture_messages(kind))),
        "GET /api/session/active": (200, envelope(active)),
        "GET /api/experimental/job": (200, envelope(jobs)),
        "GET /api/experimental/automation": (200, envelope(automations)),
        "DELETE /api/experimental/automation/aut_owned1": (200, envelope({})),
        f"POST /api/session/{HOLDER}/interrupt": (200, envelope({"interrupted": True})),
    }


def run_reaper(routes, checkout):
    server = ThreadingHTTPServer(("127.0.0.1", 0), FixtureHandler)
    server.routes = routes
    server.calls = []
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        env = dict(os.environ)
        for name in (
            "GIT_INDEX_FILE",
            "SPECKIT_GIT_RUN",
            "SPECKIT_GIT_STEP",
            "SPECKIT_COMMIT_MESSAGE_FILE",
        ):
            env.pop(name, None)
        process = subprocess.run(
            [
                sys.executable,
                str(REAPER),
                "--repository",
                REPOSITORY,
                "--checkout",
                str(checkout),
                "--server-url",
                f"http://127.0.0.1:{server.server_address[1]}",
            ],
            capture_output=True,
            text=True,
            env=env,
            timeout=30,
        )
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)
    return process, list(server.calls)


def recovered_result(interrupted):
    return {
        "kind": "recovered",
        "session_id": HOLDER,
        "decision": {
            "kind": "reclaim-exhausted",
            "recovery": {"kind": "next", "run": RUN},
            "interrupt_live_turn": interrupted,
            "preserve_source_and_native_evidence": True,
        },
        "deleted_automations": ["aut_owned1"],
        "interrupted": interrupted,
        "recovery_command": ["speckit-flow", "next", RUN, "--holder", "<NEW_CHILD_ID>"],
    }


class RepositoryIssueCycleReapTest(unittest.TestCase):
    def test_compliant_orientation_and_in_bound_operations_are_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory)
            write_run(checkout)
            routes = base_routes(
                checkout,
                "compliant",
                [job_record("sh_advance1", now_ms() - 10000)],
                {HOLDER: {"type": "running"}},
            )
            process, calls = run_reaper(routes, checkout)
            self.assertEqual(process.returncode, 0, process.stderr)
            self.assertEqual(
                json.loads(process.stdout),
                {
                    "results": [
                        {
                            "kind": "preserved",
                            "session_id": HOLDER,
                            "decision": {"kind": "preserve-in-bound"},
                        }
                    ]
                },
            )
            self.assertEqual(calls, READS)

    def test_continued_activity_exhaustion_recovers_same_occurrence(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory)
            contract_path = write_run(checkout)
            before = contract_path.read_bytes()
            routes = base_routes(
                checkout,
                "continued",
                [job_record("sh_echo1", now_ms() - 5000)],
                {HOLDER: {"type": "running"}},
            )
            process, calls = run_reaper(routes, checkout)
            self.assertEqual(process.returncode, 0, process.stderr)
            expected = recovered_result(True)
            self.assertEqual(json.loads(process.stdout), {"results": [expected]})
            self.assertEqual(
                calls,
                READS
                + [
                    "DELETE /api/experimental/automation/aut_owned1",
                    "GET /api/session/active",
                    f"POST /api/session/{HOLDER}/interrupt",
                ],
            )
            self.assertEqual(contract_path.read_bytes(), before)

    def test_idle_silence_exhaustion_skips_interrupt_and_recovers(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory)
            write_run(checkout)
            routes = base_routes(checkout, "idle", [], {})
            process, calls = run_reaper(routes, checkout)
            self.assertEqual(process.returncode, 0, process.stderr)
            expected = recovered_result(False)
            self.assertEqual(json.loads(process.stdout), {"results": [expected]})
            self.assertEqual(
                calls,
                READS
                + [
                    "DELETE /api/experimental/automation/aut_owned1",
                    "GET /api/session/active",
                ],
            )

    def test_unknown_owner_and_strict_api_failures_preserve(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory)
            routes = base_routes(checkout, "idle", [], {})
            process, calls = run_reaper(routes, checkout)
            self.assertEqual(process.returncode, 0, process.stderr)
            self.assertEqual(
                json.loads(process.stdout),
                {
                    "results": [
                        {
                            "kind": "investigate",
                            "session_id": HOLDER,
                            "ownership_gap": "holder, run or persisted operation contract is unknown",
                        }
                    ]
                },
            )
            self.assertEqual(calls, READS[:4])

        failures = [
            (
                "malformed-messages",
                lambda routes: routes.__setitem__(f"GET /api/session/{HOLDER}/message", (200, "not json")),
                READS,
            ),
            (
                "http-job-failure",
                lambda routes: routes.__setitem__("GET /api/experimental/job", (500, envelope({"error": "failed"}))),
                READS[:3],
            ),
            (
                "malformed-job",
                lambda routes: routes.__setitem__(
                    "GET /api/experimental/job",
                    (
                        200,
                        envelope(
                            [
                                {
                                    "id": "sh_bad",
                                    "sessionID": HOLDER,
                                    "kind": "shell",
                                    "status": "running",
                                    "time": {},
                                }
                            ]
                        ),
                    ),
                ),
                READS[:3],
            ),
            (
                "empty-delete-response",
                lambda routes: routes.__setitem__("DELETE /api/experimental/automation/aut_owned1", (200, "")),
                READS + ["DELETE /api/experimental/automation/aut_owned1"],
            ),
        ]
        for name, mutate, expected_calls in failures:
            with self.subTest(name=name), tempfile.TemporaryDirectory() as directory:
                checkout = Path(directory)
                write_run(checkout)
                if name == "empty-delete-response":
                    routes = base_routes(
                        checkout,
                        "continued",
                        [job_record("sh_echo1", now_ms() - 5000)],
                        {HOLDER: {"type": "running"}},
                    )
                else:
                    routes = base_routes(
                        checkout,
                        "compliant",
                        [job_record("sh_advance1", now_ms() - 10000)],
                        {HOLDER: {"type": "running"}},
                    )
                mutate(routes)
                process, calls = run_reaper(routes, checkout)
                self.assertNotEqual(process.returncode, 0, process.stdout)
                self.assertEqual(calls, expected_calls)

    def test_same_bound_wrong_command_is_reclaimed(self):
        with tempfile.TemporaryDirectory() as directory:
            checkout = Path(directory)
            write_run(checkout)
            routes = base_routes(
                checkout,
                "wrong",
                [job_record("sh_wrong1", now_ms() - 10000)],
                {HOLDER: {"type": "running"}},
            )
            process, calls = run_reaper(routes, checkout)
            self.assertEqual(process.returncode, 0, process.stderr)
            expected = recovered_result(True)
            self.assertEqual(json.loads(process.stdout), {"results": [expected]})
            self.assertEqual(
                calls,
                READS
                + [
                    "DELETE /api/experimental/automation/aut_owned1",
                    "GET /api/session/active",
                    f"POST /api/session/{HOLDER}/interrupt",
                ],
            )


if __name__ == "__main__":
    unittest.main()
