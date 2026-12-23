import fcntl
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
LEGACY_ROOT_1 = "ses_d87057280ffeX3NysMA50wKsMM"
LEGACY_ROOT_2 = "ses_d86ada621ffeaIEjkiTTj5JilP"
CHILD_1 = "ses_child000000001"
CHILD_2 = "ses_child000000002"
CHILD_3 = "ses_child000000003"
ATTENDED = "ses_attended0000001"
UNRELATED = "ses_unrelated000001"
REPLACEMENT = "ses_replacement001"
CYCLE_ROOT = "ses_cycleroot0000001"
HOLDER = "ses_holder000000001"
RUN_1 = "a2048c4b"
RUN_2 = "1d5a0b29"
RUN_ACTIVE = "beef0001"
ADVANCE_ARGV = ("speckit-flow", "advance", RUN_ACTIVE, "execute", "execute")
MODEL = "openmathos/moonshotai/kimi-k3.1-pro"


def now_ms():
    return int(time.time() * 1000)


def envelope(data):
    return json.dumps({"data": data})


def clean_env(extra=None):
    env = dict(os.environ)
    for name in (
        "GIT_INDEX_FILE",
        "SPECKIT_GIT_RUN",
        "SPECKIT_GIT_STEP",
        "SPECKIT_COMMIT_MESSAGE_FILE",
    ):
        env.pop(name, None)
    if extra is not None:
        env.update(extra)
    return env


def session_record(
    session_id,
    parent=None,
    title=None,
    agent=None,
    directory="",
    idle=False,
    archived=False,
    active_busy=False,
):
    time_field = {"created": 1000, "updated": 2000, "busy": 1500}
    if idle:
        time_field["idle"] = 1900
    if archived:
        time_field["archived"] = 1950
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
    if active_busy:
        record["time"]["busy"] = 2100
    return record


def tool_part(name, input_field, status="completed", shell_id=None):
    state = {"status": status, "input": input_field}
    if shell_id is not None:
        state["metadata"] = {"shellID": shell_id}
    return {"type": "tool", "name": name, "state": state}


def compliant_messages():
    parts = [
        tool_part("shell", {"command": "tree -a -L 3 -I .git"}),
        tool_part("read", {"path": "AGENTS.md"}),
        tool_part("read", {"path": "scripts/native_operations.py"}),
        tool_part("edit", {"path": "scripts/native_operations.py"}),
        tool_part(
            "shell",
            {"command": " ".join(ADVANCE_ARGV)},
            status="running",
            shell_id="sh_advance1",
        ),
    ]
    return [{"id": "msg_fixture1", "content": parts, "time": {"created": 1100}}]


class FixtureHandler(BaseHTTPRequestHandler):
    def log_message(self, *args):
        return None

    def handle_request(self, method):
        key = f"{method} {self.path}"
        self.server.calls.append(key)
        if method == "PATCH":
            length = int(self.headers.get("Content-Length", "0") or 0)
            raw = self.rfile.read(length) if length else b""
            try:
                payload = json.loads(raw.decode("utf-8")) if raw else None
            except (UnicodeDecodeError, ValueError):
                payload = None
            if payload != {"archived": True}:
                status, body = 400, ""
            else:
                status, body = 200, ""
                get_key = f"GET {self.path}"
                route = self.server.routes.get(get_key)
                if route is not None:
                    try:
                        record = json.loads(route[1])["data"]
                        record["time"]["archived"] = 1950
                        self.server.routes[get_key] = (route[0], envelope(record))
                    except (KeyError, TypeError, ValueError):
                        pass
        else:
            status, body = self.server.routes.get(
                key, (404, envelope({"error": "no fixture route"}))
            )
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

    def do_PATCH(self):
        self.handle_request("PATCH")


class FixtureApi:
    def __init__(self, routes):
        self.server = ThreadingHTTPServer(("127.0.0.1", 0), FixtureHandler)
        self.server.routes = routes
        self.server.calls = []
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)
        self.url = f"http://127.0.0.1:{self.server.server_address[1]}"

    def __enter__(self):
        self.thread.start()
        return self

    def __exit__(self, *args):
        self.server.shutdown()
        self.server.server_close()
        self.thread.join(timeout=5)
        return False

    def reset_calls(self):
        self.server.calls.clear()

    def calls(self):
        return list(self.server.calls)


def write_stub_bins(directory):
    speckit_flow = directory / "speckit-flow"
    speckit_flow.write_text(
        "#!/usr/bin/env python3\n"
        "import json, os, sys\n"
        "from pathlib import Path\n"
        "Path(os.environ['REPO_CYCLE_FIXTURE_CALLS']).open('a').write(json.dumps({'bin': 'speckit-flow', 'argv': sys.argv[1:]}) + '\\n')\n"
        "sys.stdout.write(Path(os.environ['REPO_CYCLE_FIXTURE_ASSIGN']).read_text())\n",
        encoding="utf-8",
    )
    opencode = directory / "opencode"
    opencode.write_text(
        "#!/usr/bin/env python3\n"
        "import json, os, sys\n"
        "from pathlib import Path\n"
        "Path(os.environ['REPO_CYCLE_FIXTURE_CALLS']).open('a').write(json.dumps({'bin': 'opencode', 'argv': sys.argv[1:]}) + '\\n')\n",
        encoding="utf-8",
    )
    tmux = directory / "tmux"
    tmux.write_text(
        "#!/usr/bin/env python3\n"
        "import json, os, sys\n"
        "from pathlib import Path\n"
        "calls_file = Path(os.environ['REPO_CYCLE_FIXTURE_CALLS'])\n"
        "calls_file.open('a').write(json.dumps({'bin': 'tmux', 'argv': sys.argv[1:]}) + '\\n')\n"
        "state_file = Path(os.environ['REPO_CYCLE_FIXTURE_TMUX_STATE'])\n"
        "state = json.loads(state_file.read_text())\n"
        "operation = sys.argv[1]\n"
        "if operation == 'list-sessions':\n"
        "    print('\\n'.join(state.keys()))\n"
        "elif operation == 'list-panes':\n"
        "    name = sys.argv[sys.argv.index('-t') + 1]\n"
        "    print(state[name])\n"
        "elif operation == 'kill-session':\n"
        "    name = sys.argv[sys.argv.index('-t') + 1]\n"
        "    del state[name]\n"
        "    state_file.write_text(json.dumps(state))\n"
        "else:\n"
        "    raise SystemExit(f'unknown fixture tmux operation {operation}')\n",
        encoding="utf-8",
    )
    for stub in (speckit_flow, opencode, tmux):
        stub.chmod(0o755)
    return speckit_flow, opencode, tmux


def run_reaper(arguments, extra_env):
    return subprocess.run(
        [sys.executable, str(REAPER), *arguments],
        capture_output=True,
        text=True,
        env=clean_env(extra_env),
        timeout=30,
    )


def read_calls(calls_file):
    if not calls_file.exists():
        return []
    return [
        json.loads(line)
        for line in calls_file.read_text(encoding="utf-8").splitlines()
        if line
    ]


def write_run(checkout, run, holder, status="running"):
    run_directory = checkout / ".specify" / "workflows" / "runs" / run
    run_directory.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [str(FLOW), "occurrence", "persist", str(run_directory / "operation-contract.json")],
        input=json.dumps(
            {
                "kind": "initial-implementation",
                "work_type": "owner-sdd",
                "run": run,
                "occurrence": "execute",
                "holder": holder,
                "checkout": str(checkout),
                "orientation": {
                    "receipt": f".specify/workflows/runs/{run}/work.md",
                    "layout_inspected": True,
                    "governing_documents_read": True,
                    "markdown_paths_scanned": True,
                    "unfamiliar_files_opened": True,
                    "relevant_documents_read": True,
                },
                "owner_surface": "scripts",
                "assigned_paths": ["scripts/native_operations.py"],
                "advance": {
                    "argv": list(ADVANCE_ARGV) if run == RUN_ACTIVE else ["speckit-flow", "advance", run, "execute", "execute"],
                    "expected_result": "execute",
                    "result_log": f".specify/workflows/runs/{run}/state.json",
                    "bound": {"seconds": 60, "source": "focused-default"},
                },
                "commission_sha256": "a" * 64,
                "recovery": {"kind": "next", "run": run},
            }
        )
        + "\n",
        text=True,
        capture_output=True,
        check=True,
    )
    (run_directory / "holder").write_text(holder + "\n", encoding="utf-8")
    (run_directory / "state.json").write_text(
        json.dumps({"status": status}), encoding="utf-8"
    )
    return run_directory


def init_checkout(directory):
    subprocess.run(["git", "init", "-q"], cwd=directory, check=True, env=clean_env())
    subprocess.run(
        ["git", "config", "user.email", "fixture@example.com"],
        cwd=directory,
        check=True,
        env=clean_env(),
    )
    subprocess.run(
        ["git", "config", "user.name", "Fixture"],
        cwd=directory,
        check=True,
        env=clean_env(),
    )
    subprocess.run(
        ["git", "config", "core.hooksPath", ".git/hooks"],
        cwd=directory,
        check=True,
        env=clean_env(),
    )
    (directory / ".gitignore").write_text(
        ".specify/workflows/runs/\n", encoding="utf-8"
    )
    (directory / "notes.txt").write_text("committed\n", encoding="utf-8")
    (directory / "scripts").mkdir(exist_ok=True)
    (directory / "scripts" / "native_operations.py").write_text(
        "# fixture\n", encoding="utf-8"
    )
    subprocess.run(["git", "add", "-A"], cwd=directory, check=True, env=clean_env())
    subprocess.run(
        ["git", "commit", "-q", "-m", "fixture"],
        cwd=directory,
        check=True,
        env=clean_env(),
    )
    (directory / "notes.txt").write_text("root-side edit\n", encoding="utf-8")
    (directory / "root-edit.txt").write_text("unowned root edit\n", encoding="utf-8")


def automation_record(automation_id, session_id, status="paused"):
    return {"id": automation_id, "sessionID": session_id, "status": status}


def migration_sessions(checkout, roots_archived=False, transferred=False):
    sessions = [
        session_record(
            LEGACY_ROOT_1,
            title=f"Repository issue cycle: {REPOSITORY}",
            agent="interactive",
            directory=str(checkout),
            archived=roots_archived,
        ),
        session_record(
            CHILD_1,
            parent=LEGACY_ROOT_1,
            title="Implement fixture one",
            agent="general",
            directory=str(checkout),
            idle=transferred,
        ),
        session_record(
            CHILD_2,
            parent=CHILD_1,
            title="Fixture grandchild",
            agent="general",
            directory=str(checkout),
            idle=transferred,
        ),
        session_record(
            LEGACY_ROOT_2,
            title=f"Repository issue cycle: {REPOSITORY}",
            agent="orchestrator",
            directory=str(checkout),
            archived=roots_archived,
        ),
        session_record(
            CHILD_3,
            parent=LEGACY_ROOT_2,
            title="Implement fixture two",
            agent="general",
            directory=str(checkout),
            idle=transferred,
        ),
        session_record(
            ATTENDED,
            title="Attended work",
            agent="interactive",
            directory=str(checkout),
            archived=True,
        ),
        session_record(
            UNRELATED, title="Unrelated work", agent="general", directory=str(checkout)
        ),
    ]
    if transferred:
        sessions.append(
            session_record(
                REPLACEMENT,
                title="Replacement holder",
                agent="general",
                directory=str(checkout),
            )
        )
    return sessions


def migration_routes(checkout, stage):
    sessions = migration_sessions(
        checkout,
        roots_archived=stage == "migrated",
        transferred=stage == "transferred" or stage == "migrated",
    )
    if stage == "initial":
        active = {
            LEGACY_ROOT_1: {"type": "running"},
            LEGACY_ROOT_2: {"type": "running"},
            CHILD_1: {"type": "running"},
            CHILD_3: {"type": "running"},
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_r1", LEGACY_ROOT_1),
            automation_record("aut_d1", CHILD_1),
            automation_record("aut_d2", CHILD_2),
            automation_record("aut_done_r1", LEGACY_ROOT_1, status="done"),
            automation_record("aut_r2", LEGACY_ROOT_2),
            automation_record("aut_d3", CHILD_3),
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    elif stage == "stopped":
        active = {
            CHILD_1: {"type": "running"},
            CHILD_3: {"type": "running"},
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_d1", CHILD_1),
            automation_record("aut_d2", CHILD_2),
            automation_record("aut_d3", CHILD_3),
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    else:
        active = {
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        if stage == "migrated":
            active[REPLACEMENT] = {"type": "running"}
            automations = [
                automation_record("aut_att", ATTENDED),
                automation_record("aut_unr", UNRELATED),
            ]
        else:
            automations = [
                automation_record("aut_d1", CHILD_1),
                automation_record("aut_d2", CHILD_2),
                automation_record("aut_d3", CHILD_3),
                automation_record("aut_att", ATTENDED),
                automation_record("aut_unr", UNRELATED),
            ]
    routes = {
        "GET /api/session": (200, envelope(sessions)),
        "GET /api/session/active": (200, envelope(active)),
        "GET /api/experimental/automation": (200, envelope(automations)),
    }
    by_id = {record["id"]: record for record in sessions}
    for root, archived in (
        (LEGACY_ROOT_1, stage == "migrated"),
        (LEGACY_ROOT_2, stage == "migrated"),
    ):
        archived_record = dict(by_id[root])
        archived_record["time"] = dict(archived_record["time"])
        if archived:
            archived_record["time"]["archived"] = 1950
        else:
            archived_record["time"].pop("archived", None)
        routes[f"GET /api/session/{root}"] = (200, envelope(archived_record))
        routes[f"POST /api/session/{root}/interrupt"] = (
            200,
            envelope({"interrupted": True}),
        )
        routes[f"PATCH /api/session/{root}"] = (200, "")
    for automation_id in ("aut_r1", "aut_r2", "aut_d1", "aut_d2", "aut_d3"):
        routes[f"DELETE /api/experimental/automation/{automation_id}"] = (
            200,
            envelope({}),
        )
    return routes


def absent_root_sessions(checkout, roots_archived=False, transferred=False):
    return [
        session_record(
            LEGACY_ROOT_1,
            title=f"Repository issue cycle: {REPOSITORY}",
            agent="orchestrator",
            directory=str(checkout),
            archived=roots_archived,
        ),
        session_record(
            CHILD_1,
            parent=LEGACY_ROOT_1,
            title="Implement fixture one",
            agent="general",
            directory=str(checkout),
            idle=transferred,
        ),
        session_record(
            CHILD_2,
            parent=CHILD_1,
            title="Fixture grandchild",
            agent="general",
            directory=str(checkout),
            idle=transferred,
        ),
        session_record(
            ATTENDED,
            title="Attended work",
            agent="interactive",
            directory=str(checkout),
        ),
        session_record(
            UNRELATED, title="Unrelated work", agent="general", directory=str(checkout)
        ),
    ]


def absent_root_routes(checkout, stage):
    sessions = absent_root_sessions(
        checkout,
        roots_archived=stage == "migrated",
        transferred=stage in {"transferred", "migrated"},
    )
    if stage == "initial":
        active = {
            LEGACY_ROOT_1: {"type": "running"},
            CHILD_1: {"type": "running"},
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_r1", LEGACY_ROOT_1),
            automation_record("aut_d1", CHILD_1),
            automation_record("aut_d2", CHILD_2),
            automation_record("aut_done_r1", LEGACY_ROOT_1, status="done"),
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    elif stage == "stopped":
        active = {
            CHILD_1: {"type": "running"},
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_d1", CHILD_1),
            automation_record("aut_d2", CHILD_2),
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    elif stage == "migrated":
        active = {
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    else:
        active = {
            ATTENDED: {"type": "running"},
            UNRELATED: {"type": "running"},
        }
        automations = [
            automation_record("aut_d1", CHILD_1),
            automation_record("aut_d2", CHILD_2),
            automation_record("aut_att", ATTENDED),
            automation_record("aut_unr", UNRELATED),
        ]
    routes = {
        "GET /api/session": (200, envelope(sessions)),
        "GET /api/session/active": (200, envelope(active)),
        "GET /api/experimental/automation": (200, envelope(automations)),
    }
    record = {item["id"]: item for item in sessions}[LEGACY_ROOT_1]
    routes[f"GET /api/session/{LEGACY_ROOT_1}"] = (200, envelope(record))
    routes[f"POST /api/session/{LEGACY_ROOT_1}/interrupt"] = (
        200,
        envelope({"interrupted": True}),
    )
    routes[f"PATCH /api/session/{LEGACY_ROOT_1}"] = (200, "")
    for automation_id in ("aut_r1", "aut_d1", "aut_d2"):
        routes[f"DELETE /api/experimental/automation/{automation_id}"] = (
            200,
            envelope({}),
        )
    return routes


def selected_prompt(command):
    return (
        f"Advance the exact native assignment returned by speckit-flow assign for {REPOSITORY}. "
        "Work and run CLI commands from the initialized owner checkout. "
        "Read AGENTS.md in full before acting. "
        "Execute exactly this returned argument vector without changing it, "
        f"adding only --holder CHILD_SESSION_ID where the returned delegation uses a holder: {command}"
    )


def actionable_prompt(skipped):
    return (
        f"Advance the exact actionable skipped obligations returned by speckit-flow assign for {REPOSITORY}. "
        "Work and run CLI commands from the initialized owner checkout. "
        "Read AGENTS.md in full before acting. "
        "Take the concrete existing native recovery, prerequisite or dependency action for each recorded obligation "
        f"without inventing a task: {json.dumps(skipped, sort_keys=True)}"
    )


def expected_root_argv(prompt):
    return [
        "run",
        "--agent",
        "orchestrator",
        "--model",
        MODEL,
        "--archived",
        "--title",
        f"Repository issue cycle: {REPOSITORY}",
        prompt,
    ]


class RepositoryIssueCycleTest(unittest.TestCase):
    def test_selected_intake_and_no_session_empty(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            checkout = root / "checkout"
            checkout.mkdir()
            bins = root / "bins"
            bins.mkdir()
            speckit_flow, opencode, tmux = write_stub_bins(bins)
            calls_file = root / "stub-calls.jsonl"
            assign_file = root / "assign.json"
            routes = {
                "GET /api/session": (
                    200,
                    envelope(
                        [
                            session_record(
                                UNRELATED, agent="general", directory=str(checkout)
                            )
                        ]
                    ),
                ),
                "GET /api/session/active": (200, envelope({})),
                "GET /api/experimental/job": (200, envelope([])),
                "GET /api/experimental/automation": (200, envelope([])),
            }
            reap_reads = [
                "GET /api/session",
                "GET /api/session/active",
                "GET /api/experimental/job",
                "GET /api/experimental/automation",
            ]
            command = f"speckit-flow start --feature specs/049-systemic-issue-investigation --tasks T006 {REPOSITORY}#79"
            assign_file.write_text(
                json.dumps({"command": command, "base_sha": "abc123", "skipped": {}}),
                encoding="utf-8",
            )
            extra = {
                "REPO_CYCLE_FIXTURE_CALLS": str(calls_file),
                "REPO_CYCLE_FIXTURE_ASSIGN": str(assign_file),
            }
            with FixtureApi(routes) as api:
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                report = json.loads(process.stdout)
                self.assertEqual(
                    report,
                    {
                        "kind": "selected",
                        "repository": REPOSITORY,
                        "assignment_command": command,
                        "assignment_argv": [
                            "speckit-flow",
                            "start",
                            "--feature",
                            "specs/049-systemic-issue-investigation",
                            "--tasks",
                            "T006",
                            f"{REPOSITORY}#79",
                        ],
                        "skipped": [],
                        "native_action": [],
                        "preserved_sessions": [],
                        "created_session": True,
                        "created_native_run": False,
                        "successful_empty": False,
                    },
                )
                self.assertEqual(api.calls(), reap_reads)
                self.assertEqual(
                    read_calls(calls_file),
                    [
                        {"bin": "speckit-flow", "argv": ["assign", REPOSITORY]},
                        {
                            "bin": "opencode",
                            "argv": expected_root_argv(selected_prompt(command)),
                        },
                    ],
                )

                calls_file.write_text("", encoding="utf-8")
                api.reset_calls()
                assign_file.write_text(
                    json.dumps({"command": None, "base_sha": "abc123", "skipped": {}}),
                    encoding="utf-8",
                )
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "kind": "empty-inventory",
                        "repository": REPOSITORY,
                        "assignment_command": None,
                        "assignment_argv": [],
                        "skipped": [],
                        "native_action": [],
                        "preserved_sessions": [],
                        "created_session": False,
                        "created_native_run": False,
                        "successful_empty": False,
                    },
                )
                self.assertEqual(api.calls(), reap_reads)
                self.assertEqual(
                    read_calls(calls_file),
                    [{"bin": "speckit-flow", "argv": ["assign", REPOSITORY]}],
                )

                calls_file.write_text("", encoding="utf-8")
                api.reset_calls()
                paused_skipped = {
                    f"{REPOSITORY}#5": [
                        "specs/049-systemic-issue-investigation unavailable"
                    ]
                }
                assign_file.write_text(
                    json.dumps(
                        {
                            "command": None,
                            "base_sha": "abc123",
                            "skipped": paused_skipped,
                        }
                    ),
                    encoding="utf-8",
                )
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                paused_report = json.loads(process.stdout)
                self.assertEqual(paused_report["kind"], "owner-paused-inventory")
                self.assertEqual(paused_report["created_session"], False)
                self.assertEqual(
                    paused_report["skipped"],
                    [
                        {
                            "issue": f"{REPOSITORY}#5",
                            "reasons": [
                                "specs/049-systemic-issue-investigation unavailable"
                            ],
                        }
                    ],
                )
                self.assertEqual(
                    read_calls(calls_file),
                    [{"bin": "speckit-flow", "argv": ["assign", REPOSITORY]}],
                )

                calls_file.write_text("", encoding="utf-8")
                api.reset_calls()
                actionable_skipped = {
                    f"{REPOSITORY}#99": ["Competing native owners", RUN_1]
                }
                assign_file.write_text(
                    json.dumps(
                        {
                            "command": None,
                            "base_sha": "abc123",
                            "skipped": actionable_skipped,
                        }
                    ),
                    encoding="utf-8",
                )
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                actionable_report = json.loads(process.stdout)
                self.assertEqual(actionable_report["kind"], "actionable-skipped")
                self.assertEqual(
                    actionable_report["native_action"],
                    [
                        f"{REPOSITORY}#99: Competing native owners",
                        f"{REPOSITORY}#99: {RUN_1}",
                    ],
                )
                self.assertEqual(actionable_report["created_session"], True)
                self.assertEqual(
                    read_calls(calls_file),
                    [
                        {"bin": "speckit-flow", "argv": ["assign", REPOSITORY]},
                        {
                            "bin": "opencode",
                            "argv": expected_root_argv(
                                actionable_prompt(actionable_skipped)
                            ),
                        },
                    ],
                )

                calls_file.write_text("", encoding="utf-8")
                api.reset_calls()
                lock_path = root / "cycle.lock"
                lock_handle = lock_path.open("a+")
                fcntl.flock(lock_handle.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--lock-file",
                        str(lock_path),
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                fcntl.flock(lock_handle.fileno(), fcntl.LOCK_UN)
                lock_handle.close()
                self.assertEqual(process.returncode, 0, process.stderr)
                busy_report = json.loads(process.stdout)
                self.assertEqual(busy_report["kind"], "flock-busy")
                self.assertEqual(busy_report["created_session"], False)
                self.assertEqual(api.calls(), [])
                self.assertEqual(read_calls(calls_file), [])

    def test_two_legacy_roots_migrate_before_timer_enablement(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            checkout = root / "checkout"
            checkout.mkdir()
            init_checkout(checkout)
            run_1 = write_run(checkout, RUN_1, CHILD_1)
            run_2 = write_run(checkout, RUN_2, CHILD_3)
            bins = root / "bins"
            bins.mkdir()
            speckit_flow, opencode, tmux = write_stub_bins(bins)
            calls_file = root / "stub-calls.jsonl"
            tmux_state_file = root / "tmux-state.json"
            tmux_state_file.write_text(
                json.dumps(
                    {
                        "legacy-one": f"{opencode} run --session {LEGACY_ROOT_1}",
                        "attended": f"{opencode} run --session {ATTENDED}",
                        "legacy-two": f"{opencode} run --session={LEGACY_ROOT_2}",
                        "unrelated": f"{opencode} run --session {UNRELATED}",
                    }
                ),
                encoding="utf-8",
            )
            inventory_file = root / "legacy-inventory.json"
            extra = {
                "REPO_CYCLE_FIXTURE_CALLS": str(calls_file),
                "REPO_CYCLE_FIXTURE_TMUX_STATE": str(tmux_state_file),
            }

            def legacy_args(operation):
                arguments = [
                    operation,
                    "--repository",
                    REPOSITORY,
                    "--checkout",
                    str(checkout),
                    "--inventory-file",
                    str(inventory_file),
                    "--tmux-bin",
                    str(tmux),
                ]
                return arguments

            with FixtureApi(migration_routes(checkout, "initial")) as api:
                process = run_reaper(
                    [*legacy_args("inventory-legacy"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                inventory = json.loads(process.stdout)
                self.assertEqual(
                    inventory,
                    {
                        "roots": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "lineages": [
                            {
                                "root": LEGACY_ROOT_1,
                                "descendants": [CHILD_1, CHILD_2],
                                "unfinished_automations": [
                                    "aut_r1",
                                    "aut_d1",
                                    "aut_d2",
                                ],
                                "assignments": [
                                    {
                                        "session_id": CHILD_1,
                                        "run": RUN_1,
                                        "checkout": str(checkout),
                                    }
                                ],
                            },
                            {
                                "root": LEGACY_ROOT_2,
                                "descendants": [CHILD_3],
                                "unfinished_automations": ["aut_r2", "aut_d3"],
                                "assignments": [
                                    {
                                        "session_id": CHILD_3,
                                        "run": RUN_2,
                                        "checkout": str(checkout),
                                    }
                                ],
                            },
                        ],
                        "unowned_edits": ["notes.txt", "root-edit.txt"],
                        "preserved_sessions": [ATTENDED, UNRELATED],
                        "preserved_active_sessions": [ATTENDED, UNRELATED],
                        "absent_roots": [],
                    },
                )
                self.assertEqual(
                    json.loads(inventory_file.read_text(encoding="utf-8")), inventory
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                    ],
                )

                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("assert-migrated"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                early = json.loads(process.stdout)
                self.assertEqual(early["decision"], "preserve-legacy-migration")
                self.assertEqual(early["old_roots_inactive_and_archived"], False)
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                    ],
                )

                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("stop-dispatch-legacy"), "--server-url", api.url],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "roots": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "interrupted": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "deleted_automations": ["aut_r1", "aut_r2"],
                    },
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/session/active",
                        f"POST /api/session/{LEGACY_ROOT_1}/interrupt",
                        "GET /api/session/active",
                        f"POST /api/session/{LEGACY_ROOT_2}/interrupt",
                        "GET /api/experimental/automation",
                        "DELETE /api/experimental/automation/aut_r1",
                        "DELETE /api/experimental/automation/aut_r2",
                    ],
                )

                api.server.routes = migration_routes(checkout, "stopped")
                api.reset_calls()
                calls_file.write_text("", encoding="utf-8")
                process = run_reaper(
                    [*legacy_args("retire-legacy"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                premature = json.loads(process.stdout)
                self.assertEqual(premature["decision"], "preserve-legacy-migration")
                self.assertEqual(
                    premature["dispositions"],
                    [
                        {
                            "session_id": CHILD_1,
                            "disposition": "unresolved",
                            "detail": RUN_1,
                        },
                        {
                            "session_id": CHILD_2,
                            "disposition": "unresolved",
                            "detail": RUN_1,
                        },
                        {
                            "session_id": CHILD_3,
                            "disposition": "unresolved",
                            "detail": RUN_2,
                        },
                    ],
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                    ],
                )
                self.assertEqual(read_calls(calls_file), [])

                (run_1 / "state.json").write_text(
                    json.dumps({"status": "completed"}), encoding="utf-8"
                )
                (run_2 / "holder").write_text(REPLACEMENT + "\n", encoding="utf-8")
                api.server.routes = migration_routes(checkout, "transferred")
                api.reset_calls()
                calls_file.write_text("", encoding="utf-8")
                process = run_reaper(
                    [*legacy_args("retire-legacy"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr + process.stdout)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "decision": "retired",
                        "dispositions": [
                            {
                                "session_id": CHILD_1,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_2,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_3,
                                "disposition": "replacement-held",
                                "detail": REPLACEMENT,
                            },
                        ],
                        "blockers": [],
                        "deleted_automations": ["aut_d1", "aut_d2", "aut_d3"],
                        "archived_roots": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "stopped_tmux_drivers": ["legacy-one", "legacy-two"],
                        "accounted_unowned_edits": ["notes.txt", "root-edit.txt"],
                    },
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                        "DELETE /api/experimental/automation/aut_d1",
                        "DELETE /api/experimental/automation/aut_d2",
                        "DELETE /api/experimental/automation/aut_d3",
                        f"PATCH /api/session/{LEGACY_ROOT_1}",
                        f"GET /api/session/{LEGACY_ROOT_1}",
                        f"PATCH /api/session/{LEGACY_ROOT_2}",
                        f"GET /api/session/{LEGACY_ROOT_2}",
                    ],
                )
                self.assertEqual(
                    read_calls(calls_file),
                    [
                        {
                            "bin": "tmux",
                            "argv": ["list-sessions", "-F", "#{session_name}"],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "legacy-one",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "attended",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "legacy-two",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "unrelated",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {"bin": "tmux", "argv": ["kill-session", "-t", "legacy-one"]},
                        {"bin": "tmux", "argv": ["kill-session", "-t", "legacy-two"]},
                    ],
                )
                remaining_tmux = json.loads(tmux_state_file.read_text(encoding="utf-8"))
                self.assertEqual(sorted(remaining_tmux), ["attended", "unrelated"])

                api.server.routes = migration_routes(checkout, "migrated")
                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("assert-migrated"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "decision": "enable-general-timer",
                        "old_roots_inactive_and_archived": True,
                        "unfinished_owned_automations": 0,
                        "returns_consumed_or_replacements_live": True,
                        "attended_unrelated_active_work_preserved": True,
                        "source_preserved": True,
                        "dispositions": [
                            {
                                "session_id": CHILD_1,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_2,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_3,
                                "disposition": "replacement-held",
                                "detail": REPLACEMENT,
                            },
                        ],
                    },
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                    ],
                )

                migrated = migration_routes(checkout, "migrated")
                migrated_sessions = [
                    record
                    for record in json.loads(migrated["GET /api/session"][1])["data"]
                    if record["id"] != ATTENDED
                ]
                migrated["GET /api/session"] = (200, envelope(migrated_sessions))
                api.server.routes = migrated
                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("assert-migrated"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                missing_attended = json.loads(process.stdout)
                self.assertEqual(
                    missing_attended["decision"], "preserve-legacy-migration"
                )
                self.assertEqual(
                    missing_attended["attended_unrelated_active_work_preserved"], False
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/automation",
                    ],
                )

            service = (
                SCRIPTS.parent
                / "dotfiles"
                / "systemd"
                / "repository-issue-cycle.service"
            ).read_text(encoding="utf-8")
            timer = (
                SCRIPTS.parent / "dotfiles" / "systemd" / "repository-issue-cycle.timer"
            ).read_text(encoding="utf-8")
            self.assertEqual(
                service,
                "[Unit]\n"
                "Description=One repository orchestration cycle in a new OpenCode session\n"
                "\n"
                "[Service]\n"
                "Type=oneshot\n"
                "WorkingDirectory=/home/dzack/ai\n"
                "ExecStart=/usr/bin/flock -n /home/dzack/.local/state/repository-issue-orchestrator/cycle.lock /home/dzack/ai/scripts/repository-issue-cycle-reap wake --repository dzackgarza/ai --checkout /home/dzack/ai\n"
                "StandardOutput=append:/home/dzack/.local/state/repository-issue-orchestrator/cycle.log\n"
                "StandardError=append:/home/dzack/.local/state/repository-issue-orchestrator/cycle.log\n",
            )
            self.assertEqual(
                timer,
                "[Unit]\nDescription=Start a repository orchestration cycle every hour\n\n[Timer]\nOnCalendar=hourly\nPersistent=false\n\n[Install]\nWantedBy=timers.target\n",
            )

    def test_absent_legacy_root_migrates_with_zero_lineage(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            checkout = root / "checkout"
            checkout.mkdir()
            init_checkout(checkout)
            run_1 = write_run(checkout, RUN_1, CHILD_1)
            bins = root / "bins"
            bins.mkdir()
            speckit_flow, opencode, tmux = write_stub_bins(bins)
            calls_file = root / "stub-calls.jsonl"
            tmux_state_file = root / "tmux-state.json"
            tmux_state_file.write_text(
                json.dumps(
                    {
                        "legacy-one": f"{opencode} run --session {LEGACY_ROOT_1}",
                        "attended": f"{opencode} run --session {ATTENDED}",
                        "legacy-two": f"{opencode} run --session={LEGACY_ROOT_2}",
                        "unrelated": f"{opencode} run --session {UNRELATED}",
                    }
                ),
                encoding="utf-8",
            )
            inventory_file = root / "legacy-inventory.json"
            extra = {
                "REPO_CYCLE_FIXTURE_CALLS": str(calls_file),
                "REPO_CYCLE_FIXTURE_TMUX_STATE": str(tmux_state_file),
            }
            inventory_reads = [
                "GET /api/session",
                "GET /api/session/active",
                "GET /api/experimental/automation",
            ]

            def legacy_args(operation):
                return [
                    operation,
                    "--repository",
                    REPOSITORY,
                    "--checkout",
                    str(checkout),
                    "--inventory-file",
                    str(inventory_file),
                    "--tmux-bin",
                    str(tmux),
                ]

            with FixtureApi(absent_root_routes(checkout, "initial")) as api:
                orphan_sessions = absent_root_sessions(checkout)
                orphan_sessions.append(
                    session_record(
                        CHILD_3,
                        parent=LEGACY_ROOT_2,
                        title="Orphaned fixture child",
                        agent="general",
                        directory=str(checkout),
                    )
                )
                api.server.routes["GET /api/session"] = (200, envelope(orphan_sessions))
                process = run_reaper(
                    [*legacy_args("inventory-legacy"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                self.assertIn(LEGACY_ROOT_2, process.stderr)
                self.assertIn("still reference it as parent", process.stderr)
                self.assertFalse(inventory_file.exists())
                self.assertEqual(api.calls(), inventory_reads)

                api.server.routes = absent_root_routes(checkout, "initial")
                api.server.routes["GET /api/experimental/automation"] = (
                    200,
                    envelope([automation_record("aut_r2", LEGACY_ROOT_2)]),
                )
                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("inventory-legacy"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                self.assertIn(LEGACY_ROOT_2, process.stderr)
                self.assertIn("automations still reference it", process.stderr)
                self.assertFalse(inventory_file.exists())
                self.assertEqual(api.calls(), inventory_reads)

                api.server.routes = absent_root_routes(checkout, "initial")
                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("inventory-legacy"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                inventory = json.loads(process.stdout)
                self.assertEqual(
                    inventory,
                    {
                        "roots": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "lineages": [
                            {
                                "root": LEGACY_ROOT_1,
                                "descendants": [CHILD_1, CHILD_2],
                                "unfinished_automations": [
                                    "aut_r1",
                                    "aut_d1",
                                    "aut_d2",
                                ],
                                "assignments": [
                                    {
                                        "session_id": CHILD_1,
                                        "run": RUN_1,
                                        "checkout": str(checkout),
                                    }
                                ],
                            },
                            {
                                "root": LEGACY_ROOT_2,
                                "descendants": [],
                                "unfinished_automations": [],
                                "assignments": [],
                            },
                        ],
                        "unowned_edits": ["notes.txt", "root-edit.txt"],
                        "preserved_sessions": [ATTENDED, UNRELATED],
                        "preserved_active_sessions": [ATTENDED, UNRELATED],
                        "absent_roots": [
                            {
                                "root": LEGACY_ROOT_2,
                                "disposition": "already-absent",
                                "evidence": "absent-from-session-list",
                            }
                        ],
                    },
                )
                self.assertEqual(
                    json.loads(inventory_file.read_text(encoding="utf-8")), inventory
                )
                self.assertEqual(api.calls(), inventory_reads)

                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("stop-dispatch-legacy"), "--server-url", api.url],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "roots": [LEGACY_ROOT_1, LEGACY_ROOT_2],
                        "interrupted": [LEGACY_ROOT_1],
                        "deleted_automations": ["aut_r1"],
                    },
                )
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/session/active",
                        f"POST /api/session/{LEGACY_ROOT_1}/interrupt",
                        "GET /api/experimental/automation",
                        "DELETE /api/experimental/automation/aut_r1",
                    ],
                )

                api.server.routes = absent_root_routes(checkout, "stopped")
                api.reset_calls()
                calls_file.write_text("", encoding="utf-8")
                process = run_reaper(
                    [*legacy_args("retire-legacy"), "--server-url", api.url], extra
                )
                self.assertNotEqual(process.returncode, 0, process.stdout)
                premature = json.loads(process.stdout)
                self.assertEqual(premature["decision"], "preserve-legacy-migration")
                self.assertEqual(
                    premature["dispositions"],
                    [
                        {
                            "session_id": CHILD_1,
                            "disposition": "unresolved",
                            "detail": RUN_1,
                        },
                        {
                            "session_id": CHILD_2,
                            "disposition": "unresolved",
                            "detail": RUN_1,
                        },
                    ],
                )
                self.assertEqual(api.calls(), inventory_reads)
                self.assertEqual(read_calls(calls_file), [])

                (run_1 / "state.json").write_text(
                    json.dumps({"status": "completed"}), encoding="utf-8"
                )
                api.server.routes = absent_root_routes(checkout, "transferred")
                api.reset_calls()
                calls_file.write_text("", encoding="utf-8")
                process = run_reaper(
                    [*legacy_args("retire-legacy"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr + process.stdout)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "decision": "retired",
                        "dispositions": [
                            {
                                "session_id": CHILD_1,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_2,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                        ],
                        "blockers": [],
                        "deleted_automations": ["aut_d1", "aut_d2"],
                        "archived_roots": [LEGACY_ROOT_1],
                        "stopped_tmux_drivers": ["legacy-one"],
                        "accounted_unowned_edits": ["notes.txt", "root-edit.txt"],
                    },
                )
                self.assertEqual(
                    api.calls(),
                    [
                        *inventory_reads,
                        "DELETE /api/experimental/automation/aut_d1",
                        "DELETE /api/experimental/automation/aut_d2",
                        f"PATCH /api/session/{LEGACY_ROOT_1}",
                        f"GET /api/session/{LEGACY_ROOT_1}",
                    ],
                )
                self.assertEqual(
                    read_calls(calls_file),
                    [
                        {
                            "bin": "tmux",
                            "argv": ["list-sessions", "-F", "#{session_name}"],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "legacy-one",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "attended",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "legacy-two",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {
                            "bin": "tmux",
                            "argv": [
                                "list-panes",
                                "-t",
                                "unrelated",
                                "-F",
                                "#{pane_start_command}",
                            ],
                        },
                        {"bin": "tmux", "argv": ["kill-session", "-t", "legacy-one"]},
                    ],
                )
                remaining_tmux = json.loads(tmux_state_file.read_text(encoding="utf-8"))
                self.assertEqual(
                    sorted(remaining_tmux), ["attended", "legacy-two", "unrelated"]
                )

                api.server.routes = absent_root_routes(checkout, "migrated")
                api.reset_calls()
                process = run_reaper(
                    [*legacy_args("assert-migrated"), "--server-url", api.url], extra
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    json.loads(process.stdout),
                    {
                        "decision": "enable-general-timer",
                        "old_roots_inactive_and_archived": True,
                        "unfinished_owned_automations": 0,
                        "returns_consumed_or_replacements_live": True,
                        "attended_unrelated_active_work_preserved": True,
                        "source_preserved": True,
                        "dispositions": [
                            {
                                "session_id": CHILD_1,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                            {
                                "session_id": CHILD_2,
                                "disposition": "delivered",
                                "detail": RUN_1,
                            },
                        ],
                    },
                )
                self.assertEqual(api.calls(), inventory_reads)

    def test_attended_unrelated_active_work_is_preserved(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            checkout = root / "checkout"
            checkout.mkdir()
            bins = root / "bins"
            bins.mkdir()
            speckit_flow, opencode, tmux = write_stub_bins(bins)
            calls_file = root / "stub-calls.jsonl"
            assign_file = root / "assign.json"
            assign_file.write_text(
                json.dumps(
                    {
                        "command": None,
                        "base_sha": "abc123",
                        "skipped": {
                            f"{REPOSITORY}#7": [
                                "Feature has an active writer",
                                RUN_ACTIVE,
                            ]
                        },
                    }
                ),
                encoding="utf-8",
            )
            run_directory = write_run(checkout, RUN_ACTIVE, HOLDER)
            contract_before = (run_directory / "operation-contract.json").read_bytes()
            holder_before = (run_directory / "holder").read_bytes()
            active_holder = session_record(
                HOLDER,
                parent=CYCLE_ROOT,
                title="Implement active fixture",
                agent="general",
                directory=str(checkout),
            )
            sessions = [
                session_record(
                    CYCLE_ROOT,
                    title=f"Repository issue cycle: {REPOSITORY}",
                    agent="orchestrator",
                    directory=str(checkout),
                ),
                active_holder,
                session_record(
                    ATTENDED,
                    title="Attended work",
                    agent="interactive",
                    directory=str(checkout),
                ),
                session_record(
                    UNRELATED,
                    title="Unrelated work",
                    agent="general",
                    directory=str(checkout),
                ),
            ]
            routes = {
                "GET /api/session": (200, envelope(sessions)),
                f"GET /api/session/{HOLDER}": (200, envelope(active_holder)),
                f"GET /api/session/{HOLDER}/message": (
                    200,
                    envelope(compliant_messages()),
                ),
                "GET /api/session/active": (
                    200,
                    envelope(
                        {
                            HOLDER: {"type": "running"},
                            ATTENDED: {"type": "running"},
                            UNRELATED: {"type": "running"},
                        }
                    ),
                ),
                "GET /api/experimental/job": (
                    200,
                    envelope(
                        [
                            {
                                "id": "sh_advance1",
                                "sessionID": HOLDER,
                                "kind": "shell",
                                "status": "running",
                                "time": {"started": now_ms() - 10000},
                            }
                        ]
                    ),
                ),
                "GET /api/experimental/automation": (
                    200,
                    envelope(
                        [
                            automation_record("aut_holder", HOLDER),
                            automation_record("aut_att", ATTENDED),
                            automation_record("aut_unr", UNRELATED),
                        ]
                    ),
                ),
            }
            extra = {
                "REPO_CYCLE_FIXTURE_CALLS": str(calls_file),
                "REPO_CYCLE_FIXTURE_ASSIGN": str(assign_file),
            }
            with FixtureApi(routes) as api:
                process = run_reaper(
                    [
                        "wake",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--speckit-flow",
                        str(speckit_flow),
                        "--opencode",
                        str(opencode),
                    ],
                    extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                report = json.loads(process.stdout)
                self.assertEqual(report["kind"], "active-in-bound-inventory")
                self.assertEqual(report["preserved_sessions"], [HOLDER])
                self.assertEqual(report["created_session"], False)
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/experimental/job",
                        "GET /api/experimental/automation",
                        f"GET /api/session/{HOLDER}",
                        f"GET /api/session/{HOLDER}/message",
                    ],
                )
                self.assertEqual(
                    read_calls(calls_file),
                    [{"bin": "speckit-flow", "argv": ["assign", REPOSITORY]}],
                )
                self.assertEqual(
                    (run_directory / "operation-contract.json").read_bytes(),
                    contract_before,
                )
                self.assertEqual((run_directory / "holder").read_bytes(), holder_before)

            init_checkout(checkout)
            write_run(checkout, RUN_1, CHILD_1)
            write_run(checkout, RUN_2, CHILD_3)
            inventory_file = root / "legacy-inventory.json"
            migration_extra = {
                "REPO_CYCLE_FIXTURE_CALLS": str(calls_file),
                "REPO_CYCLE_FIXTURE_TMUX_STATE": str(root / "tmux-state.json"),
            }
            calls_file.write_text("", encoding="utf-8")
            with FixtureApi(migration_routes(checkout, "initial")) as api:
                process = run_reaper(
                    [
                        "inventory-legacy",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--inventory-file",
                        str(inventory_file),
                    ],
                    migration_extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                inventory = json.loads(process.stdout)
                lineage_sessions = [
                    session_id
                    for lineage in inventory["lineages"]
                    for session_id in [lineage["root"], *lineage["descendants"]]
                ]
                self.assertEqual(
                    sorted(lineage_sessions),
                    sorted([LEGACY_ROOT_1, LEGACY_ROOT_2, CHILD_1, CHILD_2, CHILD_3]),
                )
                self.assertEqual(inventory["preserved_sessions"], [ATTENDED, UNRELATED])
                self.assertEqual(inventory["absent_roots"], [])
                lineage_automations = [
                    automation_id
                    for lineage in inventory["lineages"]
                    for automation_id in lineage["unfinished_automations"]
                ]
                self.assertEqual(
                    lineage_automations,
                    ["aut_r1", "aut_d1", "aut_d2", "aut_r2", "aut_d3"],
                )

                api.reset_calls()
                process = run_reaper(
                    [
                        "stop-dispatch-legacy",
                        "--repository",
                        REPOSITORY,
                        "--checkout",
                        str(checkout),
                        "--server-url",
                        api.url,
                        "--inventory-file",
                        str(inventory_file),
                    ],
                    migration_extra,
                )
                self.assertEqual(process.returncode, 0, process.stderr)
                self.assertEqual(
                    api.calls(),
                    [
                        "GET /api/session",
                        "GET /api/session/active",
                        "GET /api/session/active",
                        f"POST /api/session/{LEGACY_ROOT_1}/interrupt",
                        "GET /api/session/active",
                        f"POST /api/session/{LEGACY_ROOT_2}/interrupt",
                        "GET /api/experimental/automation",
                        "DELETE /api/experimental/automation/aut_r1",
                        "DELETE /api/experimental/automation/aut_r2",
                    ],
                )


if __name__ == "__main__":
    unittest.main()
