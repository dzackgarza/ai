import json
import os
import subprocess
import sys
import tempfile
import threading
import time
import unittest
from datetime import UTC, datetime, timedelta
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from types import SimpleNamespace
from typing import Self

SCRIPT = Path(__file__).resolve().parents[1] / "openmath-cycle-reap"
FLOW = Path(__file__).resolve().parents[2] / "spec-kit/workflows/formal/.lake/build/bin/flow"
RESULTS_REPOSITORY, RESULTS_ISSUE = "dzackgarza/openmath-status", 7
LANE_REPOSITORIES = ["valid", "timeout", "malformed", "unreadable", "new", "disk", "bad-chat", "ambiguous"]
LANE_PROVIDER = f"""import json, sys
from pathlib import Path
listed = [{{"repository": {{"repository": "owner/" + name}}}} for name in {LANE_REPOSITORIES!r}]
args = sys.argv[1:]
if args == ["github", "list", "--json"]:
    print(json.dumps(listed))
elif args == ["status", "--json"]:
    print(json.dumps([{{"repository": {{"repository": "owner/bad-chat"}}, "ref": {{}}}}]))
elif args[:2] == ["files", "get"]:
    name, key, target = args[2].split("/")[1], Path(args[3]).stem, Path(args[5])
    if (name, key) == ("timeout", "lanes"):
        sys.exit(124)
    if (name, key) == ("unreadable", "bindings"):
        sys.exit("disconnected")
    if (name, key) == ("malformed", "lanes"):
        target.write_text('{{".":[{{}}]}}')
    elif (name, key) == ("ambiguous", "lanes"):
        target.write_text('{{".":[],".":[]}}')
    elif (name, key) == ("disk", "disk"):
        target.write_text("not json")
    elif key in ("lanes", "bindings") and (name, key) != ("new", "bindings"):
        target.write_text('{{".":[]}}')
    else:
        sys.exit("no such file or directory")
else:
    sys.exit(f"unexpected provider request {{args}}")
"""


def git(*argv: str, cwd: Path) -> str:
    return subprocess.run(
        ["git", "-c", "core.hooksPath=/dev/null", *argv],
        cwd=cwd,
        check=True,
        capture_output=True,
        text=True,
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


def executable(path: Path, body: str) -> Path:
    path.write_text(f"#!{sys.executable} -IS\n{body}")
    path.chmod(0o755)
    return path


def meter(root: Path, week: float, reset_at: str) -> Path:
    """The provider meter with one fixed reading, in the form `openmath-status meter` prints."""
    reading = {
        "captured_at": datetime.now(UTC).isoformat(),
        "team": "o-83ee936b-2fce-4b8e-8fe3-47a0d304034f",
        "rows": [
            {
                "identifier": "OpenMath (5h)",
                "pct_used": 0.0,
                "reset_at": None,
                "limit_usd": 500.0,
            },
            {
                "identifier": "OpenMath (7d)",
                "pct_used": week,
                "reset_at": reset_at,
                "limit_usd": 500.0,
            },
        ],
    }
    (root / "meter.json").write_text(json.dumps(reading))
    return executable(
        root / "openmath-status-meter",
        f"print(open({str(root / 'meter.json')!r}).read())\n",
    )


def actionable_fleet(root: Path) -> tuple[Path, Path]:
    """Stand-ins for openmath-lanes and speckit-flow allocate that report one paused lane and one ready repository."""
    snapshot = {
        "dzackgarza/sage": {
            "chats": [{"chat": "chat-a", "state": "idle", "queued": []}],
            "lanes": {".": [{"run_id": "abc12345", "state": "paused"}]},
            "bindings": {".": []},
        }
    }
    allocations = {
        "dzackgarza/sage": {"state": "ready", "feature": "specs/001-fixture"}
    }
    lanes = executable(root / "openmath-lanes", f"print({json.dumps(snapshot)!r})\n")
    flow = executable(
        root / "speckit-flow",
        "import sys\n"
        "from pathlib import Path\n"
        "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
        f"target.write_text({json.dumps(allocations)!r})\n",
    )
    return lanes, flow


def driver(*argv: str, tools: Path | None = None) -> subprocess.CompletedProcess[str]:
    env = dict(os.environ)
    env["no_proxy"] = env["NO_PROXY"] = "127.0.0.1,localhost"
    if tools is not None:
        env["PATH"] = str(tools) + os.pathsep + env["PATH"]
    return subprocess.run(
        [str(FLOW), "driver", *argv], capture_output=True, text=True, timeout=120, env=env
    )


def wake(
    settings: dict,
    checkout: Path,
    lanes: Path,
    flow: Path,
    state_dir: Path,
    ai: Path,
    github: "IssueCommentsServer | None" = None,
) -> SimpleNamespace:
    """Run one wake against stand-in commands, a token provider with a fixed token, and a results issue."""
    root = state_dir.parent
    tools = root / "tools"
    tools.mkdir(exist_ok=True)
    executable(tools / "gh", "print('fixture-token')\n")
    argv = [
        "wake",
        "--checkout", str(checkout),
        "--lanes-script", str(lanes),
        "--speckit-flow", str(flow),
        "--state-dir", str(state_dir),
        "--ai-checkout", str(ai),
        "--opencode", str(settings.get("opencode", root / "no-session")),
        "--meter", str(settings.get("meter", root / "no-meter")),
        "--results-repository", RESULTS_REPOSITORY,
        "--results-issue", str(RESULTS_ISSUE),
    ]
    for name in ("session_limit", "command_limit", "restart_lost_link_after", "vm_client"):
        if name in settings:
            argv += ["--" + name.replace("_", "-"), str(settings[name])]
    if github is None:
        with IssueCommentsServer(RESULTS_REPOSITORY, RESULTS_ISSUE) as unread:
            done = driver(*argv, "--github-api", unread.url, tools=tools)
    else:
        done = driver(*argv, "--github-api", github.url, tools=tools)
    if done.returncode != 0:
        raise RuntimeError(done.stderr)
    return SimpleNamespace(**json.loads(done.stdout))


class IssueCommentsServer:
    """GitHub REST API with fixed data: create an issue comment, as the published OpenAPI description defines it.

    POST /repos/{owner}/{repo}/issues/{issue_number}/comments takes a JSON object whose required
    `body` is a string, answers 201 with an issue-comment object, 404 for an unknown issue, 401
    without a bearer token, and 422 for a request body that is not valid. `failures` answers that
    many requests with 503 first.
    """

    def __init__(self, repository: str, issue: int, failures: int = 0) -> None:
        self.comments: list[dict] = []
        self.failures = failures
        owner = self

        class Handler(BaseHTTPRequestHandler):
            def log_message(self, *args: object) -> None:
                return

            def answer(self, status: int, payload: dict) -> None:
                data = json.dumps(payload).encode()
                self.send_response(status)
                self.send_header("Content-Type", "application/json; charset=utf-8")
                self.send_header("Content-Length", str(len(data)))
                self.end_headers()
                self.wfile.write(data)

            def do_POST(self) -> None:
                length = int(self.headers.get("Content-Length", "0"))
                raw = self.rfile.read(length)
                if self.path != f"/repos/{repository}/issues/{issue}/comments":
                    self.answer(
                        404,
                        {
                            "message": "Not Found",
                            "documentation_url": "https://docs.github.com/rest",
                            "status": "404",
                        },
                    )
                    return
                if not (self.headers.get("Authorization") or "").startswith("Bearer "):
                    self.answer(
                        401,
                        {
                            "message": "Requires authentication",
                            "documentation_url": "https://docs.github.com/rest",
                            "status": "401",
                        },
                    )
                    return
                if owner.failures:
                    owner.failures -= 1
                    self.answer(
                        503,
                        {
                            "message": "Service Unavailable",
                            "documentation_url": "https://docs.github.com/rest",
                            "status": "503",
                        },
                    )
                    return
                try:
                    request = json.loads(raw)
                except ValueError:
                    request = None
                if not isinstance(request, dict) or not isinstance(
                    request.get("body"), str
                ):
                    self.answer(
                        422,
                        {
                            "message": "Validation Failed",
                            "documentation_url": "https://docs.github.com/rest",
                            "status": "422",
                        },
                    )
                    return
                number = 4000 + len(owner.comments)
                comment = {
                    "id": number,
                    "node_id": f"IC_fixture{number}",
                    "url": f"https://api.github.com/repos/{repository}/issues/comments/{number}",
                    "html_url": f"https://github.com/{repository}/issues/{issue}#issuecomment-{number}",
                    "body": request["body"],
                    "user": {"login": "dzackgarza", "id": 1, "type": "User"},
                    "created_at": "2026-12-18T08:00:00Z",
                    "updated_at": "2026-12-18T08:00:00Z",
                    "issue_url": f"https://api.github.com/repos/{repository}/issues/{issue}",
                    "author_association": "OWNER",
                }
                owner.comments.append(comment)
                self.answer(201, comment)

        self.server = ThreadingHTTPServer(("127.0.0.1", 0), Handler)
        self.url = f"http://127.0.0.1:{self.server.server_port}"
        self.thread = threading.Thread(target=self.server.serve_forever, daemon=True)

    def __enter__(self) -> Self:
        self.thread.start()
        return self

    def __exit__(self, *args: object) -> None:
        self.server.shutdown()
        self.server.server_close()


class WakePolicyTest(unittest.TestCase):
    def test_observation_failure_is_local_to_repository_and_file(self):
        with tempfile.TemporaryDirectory() as tools:
            executable(Path(tools) / "openmath-status", LANE_PROVIDER)
            done = subprocess.run(
                [str(FLOW), "lanes"], capture_output=True, text=True, timeout=60,
                env={**os.environ, "PATH": tools + os.pathsep + os.environ["PATH"]},
            )
        self.assertEqual(done.returncode, 0, done.stderr)
        observed = json.loads(done.stdout)
        self.assertEqual(set(observed), {"owner/" + name for name in LANE_REPOSITORIES})
        self.assertNotIn("observation_errors", observed["owner/valid"])
        for name, key in (("timeout", "lanes"), ("unreadable", "bindings"), ("malformed", "lanes"),
                          ("bad-chat", "chats"), ("ambiguous", "lanes")):
            entry = observed["owner/" + name]
            self.assertIsNone(entry["lanes"])
            self.assertIsNone(entry["bindings"])
            self.assertIn(key, entry["observation_errors"])
        self.assertIn("duplicate JSON key", observed["owner/ambiguous"]["observation_errors"]["lanes"])
        self.assertIn("disk", observed["owner/disk"]["observation_errors"])
        self.assertIsNone(observed["owner/new"]["bindings"])
        for name in ("valid", "disk", "new"):
            self.assertEqual(observed["owner/" + name]["lanes"], {".": []})

    def test_interrupted_and_failed_attempts_are_preserved(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            checkout = root / "openmath-status"
            checkout.mkdir()
            _, ai = ai_checkouts(root)
            state_dir = root / "preflight"
            lanes = executable(root / "openmath-lanes", "import sys\nsys.exit('denied')\n")
            flow = executable(root / "speckit-flow", "raise SystemExit(1)\n")
            with self.assertRaisesRegex(RuntimeError, "denied"):
                wake({}, checkout, lanes, flow, state_dir, ai)
            history = state_dir / "wakes"
            (history / "earlier.pending").write_text('{"outcome":"outstanding"}')
            cli = executable(root / "opencode", "print('{\"data\": []}')\n")
            done = driver("drain", "--state-dir", str(state_dir), "--opencode", str(cli))
            self.assertEqual(done.returncode, 0, done.stderr)
            rows = {item["outcome"]: item for path in history.glob("*.json")
                    for item in [json.loads(path.read_text())]}
            self.assertEqual(set(rows), {"failed", "interrupted", "drained"})
            self.assertIn("denied", rows["failed"]["failure"])
            self.assertEqual(rows["failed"]["stage"], "preflight")
            self.assertEqual(rows["interrupted"]["owner"], "engineer")
            self.assertFalse(list(history.glob("*.pending")))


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
                    "GET /api/session?parentID=busy": {"data": []},
                    "GET /api/session?parentID=idle": {"data": []},
                    "DELETE /api/experimental/automation/active": {"data": {}},
                    "POST /api/session/busy/interrupt": {"data": {}},
                    "POST /api/session/idle/interrupt": {"data": {}},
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
                done = driver("reap", "--opencode", str(cli), "--state-dir", str(root / "preflight"))
                self.assertEqual(done.returncode, 0, done.stderr)
                calls = (root / "calls").read_text().splitlines()
                self.assertEqual(
                    [call for call in calls if not call.startswith("GET ")],
                    [
                        "DELETE /api/experimental/automation/active",
                        "POST /api/session/busy/interrupt",
                        "POST /api/session/idle/interrupt",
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
            settings = {}
            settings["opencode"] = str(opencode)
            settings["meter"] = meter(
                root, 5.7, "2026-12-25T01:31:11Z"
            )
            snapshot_file.write_text(json.dumps(empty_snapshot))
            allocations_file.write_text(json.dumps(empty_allocations))
            _, ai = ai_checkouts(root)
            report = wake(settings, checkout, lanes, flow, state_dir, ai)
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
            report = wake(settings, checkout, lanes, flow, state_dir, ai)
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
                settings = {}
                report = wake(
                    settings, checkout, lanes, flow, root / "preflight", ai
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

    def test_each_wake_posts_its_result_where_it_can_be_read_off_the_host(self):
        """The cycle's allocations and step outcomes reach GitHub without anyone on the host.

        A wake that runs a session posts one comment: the ai revision, the measured allocations,
        how the session ended, and each orchestrator run whose status changed, with its steps,
        allocations, decisions and receipts. A run already shown is not shown again. A failed post
        leaves the runs unshown, so the next wake carries them. A wake with nothing actionable
        posts only when its allocations differ from the last posted ones. Before starting its
        session, a wake posts every run that ended unshown, such as one left by a session before
        this version of the wake, so it appears without waiting for another cycle.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue, failures=2) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            runs = checkout / ".specify/workflows/runs"
            runs.mkdir(parents=True)
            old = runs / "0ld00000"
            old.mkdir()
            (old / "state.json").write_text(
                json.dumps(
                    {
                        "run_id": "0ld00000",
                        "workflow_id": "openmath-orchestrator",
                        "status": "completed",
                        "step_results": {},
                    }
                )
            )
            os.utime(old / "state.json", (1, 1))
            prior = runs / "pr10r000"
            prior.mkdir()
            (prior / "state.json").write_text(
                json.dumps(
                    {
                        "run_id": "pr10r000",
                        "workflow_id": "openmath-orchestrator",
                        "status": "failed",
                        "current_step_id": "dispatch",
                        "step_results": {
                            "dispatch": {
                                "type": "shell",
                                "status": "failed",
                                "output": {"stderr": "upload not confirmed"},
                            }
                        },
                    }
                )
            )
            other = runs / "07he0000"
            other.mkdir()
            (other / "state.json").write_text(
                json.dumps(
                    {
                        "run_id": "07he0000",
                        "workflow_id": "review",
                        "status": "failed",
                        "step_results": {},
                    }
                )
            )
            snapshot_file = root / "snapshot.json"
            snapshot_file.write_text(
                json.dumps(
                    {
                        "dzackgarza/lean-cas-dsl-leaf-contracts": {
                            "lanes": {".": [{"run_id": "d709e669", "state": "paused"}]}
                        },
                        "dzackgarza/lean-categories": {"lanes": {".": []}},
                    }
                )
            )
            allocations = {
                "dzackgarza/lean-cas-dsl-leaf-contracts": {
                    "state": "held",
                    "reason": "an open run holds specs/001-leaf",
                    "held_by": [{"run_id": "d709e669"}],
                },
                "dzackgarza/lean-categories": {
                    "state": "not_ready",
                    "reason": "itree next names #264",
                },
            }
            allocations_file = root / "allocations.json"
            allocations_file.write_text(json.dumps(allocations))
            lanes = root / "openmath-lanes"
            lanes.write_text(
                f"#!{sys.executable} -IS\nprint(open({str(snapshot_file)!r}).read())\n"
            )
            lanes.chmod(0o755)
            flow = root / "speckit-flow"
            flow.write_text(
                f"#!{sys.executable} -IS\n"
                "import sys\n"
                "from pathlib import Path\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                f"target.write_text(open({str(allocations_file)!r}).read())\n"
            )
            flow.chmod(0o755)
            cycle = {
                "run_id": "c4c1e000",
                "workflow_id": "openmath-orchestrator",
                "status": "completed",
                "current_step_id": "cycle-action-evidence",
                "step_results": {
                    "collect": {"type": "shell", "status": "completed", "output": {}},
                    "dispatch": {"type": "shell", "status": "completed", "output": {}},
                },
            }
            plan = {
                "decisions": {
                    "dzackgarza/lean-cas-dsl-leaf-contracts:d709e669": {
                        "repository": "dzackgarza/lean-cas-dsl-leaf-contracts",
                        "run_id": "d709e669",
                        "state": "paused",
                        "kind": "send",
                        "line": "speckit-flow next d709e669 --holder chat-a",
                    },
                    "repository:dzackgarza/lean-categories": {
                        "repository": "dzackgarza/lean-categories",
                        "run_id": "",
                        "state": "not_ready",
                        "kind": "wait",
                        "wait": {"kind": "planning", "evidence": "#264 | first"},
                    },
                }
            }
            receipts = {
                "d709e669": {"outcome": "delivered", "message_id": "m1"},
                "8967458e": {
                    "wait": {
                        "kind": "uncertain",
                        "operation": "recovery.md upload",
                        "evidence": "Traceback (most recent call last): "
                        + "frame " * 300
                        + "ValueError: chat chat-x is archived",
                    }
                },
            }
            observed = {
                "lanes": [
                    {
                        "key": "dzackgarza/lean-cas-dsl-leaf-contracts:d709e669",
                        "work_unit": "specs/001-leaf:T005",
                        "step": "plan-review:await-plan-review",
                    }
                ]
            }
            returns = {
                "e5bbd6a5": {
                    "cause": "review",
                    "send": True,
                    "action": "Give the review receipt receipt.json to its native consumer review-plan.",
                },
                "899be072": {
                    "cause": "tool",
                    "wait": {"kind": "dependency", "evidence": "installation owner"},
                },
            }
            plan["commands"] = [
                {
                    "id": "dzackgarza/lean-cas-dsl-leaf-contracts:d709e669",
                    "command": "say",
                },
                {"id": "repository:dzackgarza/lean-categories", "command": "comment"},
            ]
            opencode = root / "opencode"
            opencode.write_text(
                f"#!{sys.executable} -IS\n"
                "import json\n"
                "from pathlib import Path\n"
                f"runs = Path({str(runs)!r})\n"
                "run_id = f'c4c1e00{len(list(runs.glob(\"c4c1e*\")))}'\n"
                "run = runs / run_id\n"
                "run.mkdir()\n"
                f"(run / 'state.json').write_text(json.dumps({{**{cycle!r}, 'run_id': run_id}}))\n"
                f"(run / 'allocations.json').write_text(json.dumps({allocations!r}))\n"
                f"(run / 'plan.json').write_text(json.dumps({plan!r}))\n"
                f"(run / 'receipts.json').write_text(json.dumps({receipts!r}))\n"
                f"(run / 'facts.json').write_text(json.dumps({observed!r}))\n"
                f"(run / 'returns.json').write_text(json.dumps({returns!r}))\n"
                "(run / 'receipts').mkdir()\n"
                "stem = run / 'receipts' / 'dzackgarza_lean-cas-dsl-leaf-contracts_d709e669.json'\n"
                "stem.with_name(stem.name + '.exit').write_text('0\\n')\n"
                "stem.with_name(stem.name + '.out').write_text('{\"outcome\": \"delivered\"}')\n"
            )
            opencode.chmod(0o755)
            settings = {}
            settings["opencode"] = str(opencode)
            settings["meter"] = meter(
                root, 5.7, "2026-12-25T01:31:11Z"
            )
            publication = github
            _, ai = ai_checkouts(root)
            state_dir = root / "preflight"

            failed = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertTrue(failed.published.startswith("failed: "), failed.published)
            self.assertEqual(github.comments, [])

            first = wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertEqual(len(github.comments), 2)
            self.assertEqual(first.published, github.comments[1]["html_url"])
            carried = github.comments[0]["body"]
            for shown in (
                "Session: starting; these runs ended before it.",
                "### Cycle run `pr10r000`: failed",
                "Stopped at `dispatch`: upload not confirmed",
                "### Cycle run `c4c1e000`: completed",
            ):
                self.assertIn(shown, carried)
            body = github.comments[1]["body"]
            for shown in (
                "Session: ended.",
                "| dzackgarza/lean-cas-dsl-leaf-contracts | held | d709e669 | an open run holds specs/001-leaf |",
                "### Cycle run `c4c1e001`: completed",
                "`collect` completed, `dispatch` completed",
                "| d709e669 | specs/001-leaf:T005 | plan-review:await-plan-review | paused | send | speckit-flow next d709e669 --holder chat-a |",
                "- `e5bbd6a5`: cause review; sends: Give the review receipt receipt.json to its native consumer review-plan.",
                "- `899be072`: cause tool; waits (dependency): installation owner",
                "| wait | planning: #264 \\| first |",
                "- `d709e669`: delivered",
                "- `8967458e`: waits (uncertain, at recovery.md upload): …",
                "ValueError: chat chat-x is archived",
                '- `dzackgarza/lean-cas-dsl-leaf-contracts:d709e669`: exit 0: {"outcome": "delivered"}',
                "- `repository:dzackgarza/lean-categories`: no exit status recorded",
            ):
                self.assertIn(shown, body)
            for hidden in ("0ld00000", "07he0000", "pr10r000", "c4c1e000"):
                self.assertNotIn(hidden, body)

            wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertEqual(len(github.comments), 3)
            self.assertIn("### Cycle run `c4c1e002`", github.comments[2]["body"])
            self.assertNotIn("c4c1e001", github.comments[2]["body"])

            snapshot_file.write_text(
                json.dumps(
                    {"dzackgarza/lean-categories": {"lanes": {".": []}}}
                )
            )
            quiet = {
                "dzackgarza/lean-categories": {
                    "state": "not_ready",
                    "reason": "itree next names #264",
                }
            }
            allocations_file.write_text(json.dumps(quiet))
            report = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertFalse(report.actionable)
            self.assertEqual(len(github.comments), 4)
            self.assertIn("Session: none started", github.comments[3]["body"])
            report = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertEqual((report.published, len(github.comments)), ("unchanged", 4))


    def test_a_session_past_the_turn_limit_is_stopped_and_its_result_posted(self):
        """A cycle session ends within the turn limit, so its result posts and the next cycle can start.

        The wake waits for its session, and while it waits the timer starts no other wake, so
        nothing else ends a session that keeps running. Past SESSION_LIMIT the wake stops the
        session's process group, interrupts the cycle session and every descendant through the
        OpenCode API regardless of title or busy state, deletes their unfinished automations,
        preserves unrelated sessions, posts the result with how the session ended, and fails.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            snapshot_file = root / "snapshot.json"
            snapshot_file.write_text(
                json.dumps(
                    {
                        "dzackgarza/sage": {
                            "chats": [
                                {"chat": "chat-a", "state": "idle", "queued": []}
                            ],
                            "lanes": {".": [{"run_id": "abc12345", "state": "paused"}]},
                            "bindings": {".": []},
                        }
                    }
                )
            )
            allocations_file = root / "allocations.json"
            allocations_file.write_text(
                json.dumps(
                    {
                        "dzackgarza/sage": {
                            "state": "ready",
                            "feature": "specs/001-fixture",
                        }
                    }
                )
            )
            lanes = root / "openmath-lanes"
            lanes.write_text(
                f"#!{sys.executable} -IS\nprint(open({str(snapshot_file)!r}).read())\n"
            )
            lanes.chmod(0o755)
            flow = root / "speckit-flow"
            flow.write_text(
                f"#!{sys.executable} -IS\n"
                "import sys\n"
                "from pathlib import Path\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                f"target.write_text(open({str(allocations_file)!r}).read())\n"
            )
            flow.chmod(0o755)
            cycle = {
                "id": "cycle",
                "title": "OpenMath cycle",
                "time": {"busy": 1, "idle": 2},
            }
            child = {
                "id": "child",
                "parentID": "cycle",
                "title": "CLI executor",
                "time": {"busy": 1, "idle": 2},
            }
            grandchild = {
                "id": "grandchild",
                "parentID": "child",
                "title": "Research worker",
                "time": {"busy": 2, "idle": 1},
            }
            unrelated = {
                "id": "unrelated",
                "title": "OpenMath cycle discussion",
                "time": {"busy": 2, "idle": 1},
            }
            automations = [
                {
                    "id": f"{owner}-automation",
                    "name": f"{owner}-automation",
                    "sessionID": owner,
                    "status": "paused",
                }
                for owner in ("cycle", "child", "unrelated")
            ]
            responses = {
                "GET /api/experimental/automation": {"data": automations},
                "GET /api/session/cycle": {"data": cycle},
                "GET /api/session/child": {"data": child},
                "GET /api/session/unrelated": {"data": unrelated},
                "GET /api/session?parentID=cycle": {"data": [child]},
                "GET /api/session?parentID=child": {"data": [grandchild]},
                "GET /api/session?parentID=grandchild": {"data": []},
                "GET /api/session": {"data": [cycle, child, grandchild, unrelated]},
                "DELETE /api/experimental/automation/cycle-automation": {"data": {}},
                "DELETE /api/experimental/automation/child-automation": {"data": {}},
                "POST /api/session/cycle/interrupt": {"data": {}},
                "POST /api/session/child/interrupt": {"data": {}},
                "POST /api/session/grandchild/interrupt": {"data": {}},
            }
            (root / "responses.json").write_text(json.dumps(responses))
            opencode = root / "opencode"
            opencode.write_text(
                f"#!{sys.executable} -IS\n"
                "import json, os, subprocess, sys, time\n"
                "from pathlib import Path\n"
                f"root = Path({str(root)!r})\n"
                "if sys.argv[1] == 'run':\n"
                "    child = subprocess.Popen(['sleep', '60'])\n"
                "    (root / 'session.pids').write_text(f'{os.getpid()} {child.pid}')\n"
                "    time.sleep(60)\n"
                "else:\n"
                "    request = ' '.join(sys.argv[2:])\n"
                "    with (root / 'calls').open('a') as calls:\n"
                "        calls.write(request + '\\n')\n"
                "    data = json.loads((root / 'responses.json').read_text())\n"
                "    if request.startswith('DELETE '):\n"
                "        for a in data['GET /api/experimental/automation']['data']:\n"
                "            if request.endswith('/' + a['id']): a['status'] = 'done'\n"
                "    if request.startswith('POST '):\n"
                "        for query, result in data.items():\n"
                "            if query.startswith('GET /api/session') and isinstance(result['data'], list):\n"
                "                for session in result['data']:\n"
                "                    if request.endswith('/' + session['id'] + '/interrupt'): session['time']['idle'] = 3\n"
                "    (root / 'responses.json').write_text(json.dumps(data))\n"
                "    print(json.dumps(data[request]))\n"
            )
            opencode.chmod(0o755)
            settings = {}
            settings["opencode"] = str(opencode)
            settings["meter"] = meter(
                root, 5.7, "2026-12-25T01:31:11Z"
            )
            settings["session_limit"] = 2
            publication = github
            _, ai = ai_checkouts(root)
            started = time.monotonic()
            with self.assertRaisesRegex(RuntimeError, "past the 2-second turn limit"):
                wake(
                    settings, checkout, lanes, flow, root / "preflight", ai, publication
                )
            self.assertLess(time.monotonic() - started, 30)
            for pid in (root / "session.pids").read_text().split():
                status = Path(f"/proc/{pid}/status")
                running = status.exists() and "State:\tZ" not in status.read_text()
                self.assertFalse(running, f"session process {pid} still runs")
            self.assertEqual(
                [
                    call
                    for call in (root / "calls").read_text().splitlines()
                    if not call.startswith("GET ")
                ],
                [
                    "DELETE /api/experimental/automation/cycle-automation",
                    "DELETE /api/experimental/automation/child-automation",
                    "POST /api/session/cycle/interrupt",
                    "POST /api/session/child/interrupt",
                    "POST /api/session/grandchild/interrupt",
                ],
            )
            self.assertEqual(len(github.comments), 1)
            self.assertIn(
                "Session: failed: ran past the 2-second turn limit",
                github.comments[0]["body"],
            )

    def test_a_wake_whose_measurement_fails_posts_the_failure_once(self):
        """A wake that cannot measure the fleet still posts why, so a failing cycle is not silent.

        The failure is posted once; later wakes that fail the same way post nothing new, and the
        next wake that measures posts again.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            lanes = root / "openmath-lanes"
            lanes.write_text(
                f"#!{sys.executable} -IS\n"
                "import sys\n"
                "sys.exit('openmath-lanes: the chat list request failed')\n"
            )
            lanes.chmod(0o755)
            flow = root / "speckit-flow"
            flow.write_text(f"#!{sys.executable} -IS\nraise SystemExit(1)\n")
            flow.chmod(0o755)
            settings = {}
            publication = github
            _, ai = ai_checkouts(root)
            state_dir = root / "preflight"
            for _ in range(2):
                with self.assertRaisesRegex(RuntimeError, "chat list request failed"):
                    wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertEqual(len(github.comments), 1)
            body = github.comments[0]["body"]
            self.assertIn("Session: none started: the measurement failed:", body)
            self.assertIn("openmath-lanes: the chat list request failed", body)
            snapshot = root / "snapshot.json"
            snapshot.write_text(json.dumps({"dzackgarza/sage": {"lanes": {".": []}}}))
            lanes.write_text(
                f"#!{sys.executable} -IS\nprint(open({str(snapshot)!r}).read())\n"
            )
            flow.write_text(
                f"#!{sys.executable} -IS\n"
                "import json, sys\n"
                "from pathlib import Path\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                "target.write_text(json.dumps({'dzackgarza/sage': {'state': 'not_ready', 'reason': 'no ready unit'}}))\n"
            )
            report = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertFalse(report.actionable)
            self.assertEqual(len(github.comments), 2)
            self.assertIn("no ready unit", github.comments[1]["body"])

    def test_a_lost_vm_link_is_restarted_once_it_outlasts_the_limit(self):
        """A team VM that stays at stage `waiting_for_link` gets the restart of openmath-status TRAPS.md.

        The client's message is the one the cycle posted on rack on 2026-12-23: the stage and
        the advice to restart. Without `--restart-lost-link-after` the cycle names the loss and
        never restarts. With it, the first failing wake records when the loss was seen, and a
        wake inside the limit posts nothing new. Past the limit, timed from that first sighting,
        the restart also needs the last measured wake to have found every project's `.scratch`
        empty, because the restart deletes it: an entry there keeps the VM running and the post
        names the project. Once a measured wake finds `.scratch` empty, the first failing wake
        past the limit runs the restart once and posts that it did; a later loss is timed afresh.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            lost = root / "lost"
            snapshot = root / "snapshot.json"
            snapshot.write_text(json.dumps({"dzackgarza/sage": {"lanes": {".": []}}}))
            lanes = executable(
                root / "openmath-lanes",
                "import sys\n"
                f"from pathlib import Path\n"
                f"if Path({str(lost)!r}).exists():\n"
                "    sys.exit('openmath-status status exited 124: The VM of team o-1 is at stage "
                "waiting_for_link. If it stays there, run `openmath-status vm restart`; "
                "the restart ends every process.')\n"
                f"print(open({str(snapshot)!r}).read())\n",
            )
            flow = executable(
                root / "speckit-flow",
                "import json, sys\n"
                "from pathlib import Path\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                "target.write_text(json.dumps({'dzackgarza/sage': {'state': 'not_ready', 'reason': 'no ready unit'}}))\n",
            )
            scratch = root / "scratch.json"
            restarts = root / "restarts"
            client = executable(
                root / "openmath-status-client",
                "import sys\n"
                "if sys.argv[1:3] == ['vm', 'restart']:\n"
                f"    open({str(restarts)!r}, 'a').write('restart\\n')\n"
                "    print('Restarted the VM.')\n"
                "elif sys.argv[1:] == ['files', 'list', 'dzackgarza/sage', '.scratch', '--json']:\n"
                f"    print(open({str(scratch)!r}).read())\n"
                "else:\n"
                "    sys.exit('unexpected call: ' + ' '.join(sys.argv[1:]))\n",
            )
            _, ai = ai_checkouts(root)
            lost.touch()
            unset = {"vm_client": client}
            for _ in range(2):
                with self.assertRaisesRegex(RuntimeError, "waiting_for_link"):
                    wake(unset, checkout, lanes, flow, root / "unset", ai, github)
                time.sleep(1.1)
            self.assertFalse(restarts.exists())
            self.assertEqual(len(github.comments), 1)
            self.assertIn("this cycle does not restart the VM", github.comments[0]["body"])

            state_dir = root / "preflight"
            waiting = {"restart_lost_link_after": 3600, "vm_client": client}
            settings = {"restart_lost_link_after": 1, "vm_client": client}

            def lost_wake(chosen: dict, expected: str) -> str:
                with self.assertRaisesRegex(RuntimeError, expected):
                    wake(chosen, checkout, lanes, flow, state_dir, ai, github)
                return github.comments[-1]["body"]

            lost.unlink()
            scratch.write_text(json.dumps([{"name": "wt387", "kind": "directory"}]))
            wake(settings, checkout, lanes, flow, state_dir, ai, github)
            lost.touch()
            lost_wake(waiting, "waiting_for_link")
            count = len(github.comments)
            self.assertIn("the cycle restarts the VM once the loss lasts 3600 seconds", github.comments[-1]["body"])
            lost_wake(waiting, "waiting_for_link")
            self.assertEqual(len(github.comments), count)
            time.sleep(1.1)
            body = lost_wake(settings, "dzackgarza/sage held entries")
            self.assertIn("so the cycle does not restart the VM", body)
            self.assertFalse(restarts.exists())

            lost.unlink()
            scratch.write_text("[]")
            wake(settings, checkout, lanes, flow, state_dir, ai, github)
            lost.touch()
            lost_wake(waiting, "waiting_for_link")
            time.sleep(1.1)
            body = lost_wake(settings, "restarted the VM")
            self.assertIn("the cycle restarted the VM, which ended every process on it: Restarted the VM.", body)
            self.assertEqual(restarts.read_text(), "restart\n")
            lost_wake(settings, "the cycle restarts the VM once the loss lasts 1 seconds")
            time.sleep(1.1)
            lost_wake(settings, "no record of each project's .scratch")
            self.assertEqual(restarts.read_text(), "restart\n")

    def test_a_wake_that_the_meter_shows_cannot_run_starts_no_session(self):
        """A wake while the provider allowance is used up says so and starts nothing.

        The readings are those of rack on 2026-12-18: 100.09 % of the 7-day window at 16:09Z with
        the reset time that the six provider refusals of 16:22Z to 17:33Z named, and 0.1 % at
        17:52Z after the window restarted. With the first reading the wake posts `none started`
        with the reset time, once, starts no session and returns; with the second it runs its
        session.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            lanes, flow = actionable_fleet(root)
            sessions = root / "sessions"
            opencode = executable(
                root / "opencode",
                f"import sys\nopen({str(sessions)!r}, 'a').write(sys.argv[1] + '\\n')\n",
            )
            settings = {}
            settings["opencode"] = str(opencode)
            publication = github
            _, ai = ai_checkouts(root)
            state_dir = root / "preflight"

            settings["meter"] = meter(
                root, 98.2, "2026-12-25T06:05:17Z"
            )
            before = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertTrue(before.created_session, before)
            self.assertEqual(sessions.read_text().splitlines(), ["run"])
            self.assertEqual(len(github.comments), 1)

            reset = (datetime.now(UTC) + timedelta(days=7)).isoformat()
            settings["meter"] = meter(
                root, 100.0906967956, reset
            )
            refused = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertEqual(
                (refused.actionable, refused.created_session), (True, False), refused
            )
            self.assertEqual(sessions.read_text().splitlines(), ["run"])
            self.assertEqual(len(github.comments), 2)
            self.assertEqual(refused.published, github.comments[1]["html_url"])
            self.assertIn(
                "Session: none started: the OpenMath (7d) allowance is used up; "
                f"the meter gives its reset as {reset}.",
                github.comments[1]["body"],
            )
            again = wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertEqual(
                (again.created_session, again.published, len(github.comments)),
                (False, "unchanged", 2),
            )
            self.assertEqual(sessions.read_text().splitlines(), ["run"])

            settings["meter"] = meter(
                root, 0.1, "2026-12-25T17:47:08Z"
            )
            after = wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertTrue(after.created_session, after)
            self.assertEqual(sessions.read_text().splitlines(), ["run", "run"])
            self.assertIn("Session: ended.", github.comments[2]["body"])

    def test_a_preflight_command_past_its_bound_names_what_it_waited_on(self):
        """A preflight command that passes its bound is stopped, and the posted failure names its wait.

        The allocate stand-in waits for a lock that another process holds for longer than the
        bound. The wake stops the command, fails, and posts the failure with the waiting
        process and the holder of the lock.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            lanes = executable(
                root / "openmath-lanes",
                'print(\'{"dzackgarza/sage": {"lanes": {".": []}}}\')\n',
            )
            lock = root / ".owner-sdd.lock"
            flow = executable(
                root / "speckit-flow",
                "import fcntl, json, sys\n"
                "from pathlib import Path\n"
                f"handle = open({str(lock)!r}, 'a')\n"
                "fcntl.flock(handle, fcntl.LOCK_EX)\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                "target.write_text(json.dumps({'dzackgarza/sage': {'state': 'not_ready'}}))\n",
            )
            holder = subprocess.Popen(
                [
                    sys.executable,
                    "-c",
                    "import fcntl, sys, time\n"
                    "handle = open(sys.argv[1], 'a')\n"
                    "fcntl.flock(handle, fcntl.LOCK_EX)\n"
                    "print('held', flush=True)\n"
                    "time.sleep(6)\n",
                    str(lock),
                    "other-run-holding-the-lock",
                ],
                stdout=subprocess.PIPE,
                text=True,
            )
            self.addCleanup(holder.wait)
            self.addCleanup(holder.kill)
            self.assertEqual(holder.stdout.readline(), "held\n")
            settings = {}
            settings["opencode"] = str(root / "no-session")
            settings["command_limit"] = 2
            publication = github
            _, ai = ai_checkouts(root)
            with self.assertRaises(RuntimeError):
                wake(
                    settings, checkout, lanes, flow, root / "preflight", ai, publication
                )
            self.assertIsNone(holder.poll())
            self.assertEqual(len(github.comments), 1)
            body = github.comments[0]["body"]
            self.assertIn("Session: none started: the measurement failed:", body)
            self.assertIn(f"{flow} allocate --lanes", body)
            self.assertIn("timed out after 2 seconds", body)
            self.assertIn(
                f"waits for a lock that pid {holder.pid} holds (`{sys.executable} -c ",
                body,
            )
            self.assertIn("other-run-holding-the-lock", body)

    def test_a_wake_does_not_run_uncommitted_source(self):
        """The wake runs the scripts of the ai checkout only as a revision holds them.

        With an uncommitted edit of scripts/speckit-flow in the checkout, the wake runs neither
        the lane snapshot nor the allocation, starts no session, posts the edited path and
        fails. With the file as committed, it measures.
        """
        repository, issue = "dzackgarza/openmath-status", 7
        with (
            tempfile.TemporaryDirectory() as directory,
            IssueCommentsServer(repository, issue) as github,
        ):
            root = Path(directory)
            checkout = root / "openmath-status"
            checkout.mkdir()
            origin, ai = ai_checkouts(root)
            calls = root / "calls"
            (origin / "scripts").mkdir()
            committed_lanes = executable(
                origin / "scripts/openmath-lanes",
                f"open({str(calls)!r}, 'a').write('openmath-lanes\\n')\n"
                'print(\'{"dzackgarza/sage": {"lanes": {".": []}}}\')\n',
            ).read_text()
            committed_flow = executable(
                origin / "scripts/speckit-flow",
                "import sys\n"
                "from pathlib import Path\n"
                f"open({str(calls)!r}, 'a').write('speckit-flow allocate\\n')\n"
                "target = Path(sys.argv[sys.argv.index('--lanes') + 1]).with_name('allocations.json')\n"
                'target.write_text(\'{"dzackgarza/sage": {"state": "not_ready", "reason": "no ready unit"}}\')\n',
            ).read_text()
            git("add", "scripts", cwd=origin)
            git("commit", "-q", "-m", "scripts", cwd=origin)
            git("pull", "-q", "--ff-only", cwd=ai)
            self.assertEqual(
                (ai / "scripts/openmath-lanes").read_text(), committed_lanes
            )
            (ai / "scripts/speckit-flow").write_text(
                committed_flow + "DISCOVERY_PRUNES = {'.git', '.specify'}\n"
            )
            settings = {}
            settings["opencode"] = str(root / "no-session")
            publication = github
            state_dir = root / "preflight"
            lanes, flow = ai / "scripts/openmath-lanes", ai / "scripts/speckit-flow"
            with self.assertRaises(RuntimeError):
                wake(settings, checkout, lanes, flow, state_dir, ai, publication)
            self.assertFalse(
                calls.exists(), calls.read_text() if calls.exists() else ""
            )
            self.assertEqual(len(github.comments), 1)
            self.assertIn(
                "Session: none started: the ai checkout holds uncommitted source: scripts/speckit-flow.",
                github.comments[0]["body"],
            )
            (ai / "scripts/speckit-flow").write_text(committed_flow)
            report = wake(
                settings, checkout, lanes, flow, state_dir, ai, publication
            )
            self.assertFalse(report.actionable, report)
            self.assertEqual(
                calls.read_text().splitlines(),
                ["openmath-lanes", "speckit-flow allocate"],
            )
            self.assertIn("no ready unit", github.comments[1]["body"])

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
            "GET /api/session": (0, json.dumps({"data": cycles}), ""),
            "GET /api/session?parentID=first": (0, '{"data":[]}', ""),
            "GET /api/session?parentID=second": (0, '{"data":[]}', ""),
            "GET /api/experimental/automation": (
                0,
                json.dumps({"data": automations}),
                "",
            ),
            "DELETE /api/experimental/automation/one": (0, "", ""),
            "DELETE /api/experimental/automation/two": (0, "", ""),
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
            (ordered[0], (0, "", ""), "returned malformed JSON"),
            (ordered[1], (0, "not JSON", ""), "returned malformed JSON"),
            (
                ordered[1],
                (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"),
                "failed with exit 1",
            ),
            (
                ordered[4],
                (1, '{"_tag":"AutomationNotFoundError"}', "HTTP 404 Not Found\n"),
                "failed with exit 1",
            ),
            (ordered[7], (0, "", ""), "returned malformed JSON"),
            (ordered[6], (0, "", ""), "returned malformed JSON"),
            (
                ordered[6],
                (1, '{"_tag":"SessionNotFoundError"}', "HTTP 404 Not Found\n"),
                "failed with exit 1",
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
                done = driver("reap", "--opencode", str(cli), "--state-dir", str(root / "preflight"))
                if error is None:
                    self.assertEqual(done.returncode, 0, done.stderr)
                    expected = ordered
                else:
                    self.assertEqual(done.returncode, 1, done.stderr)
                    self.assertIn(error, done.stderr)
                    expected = ordered[: ordered.index(failed_request) + 1]
                self.assertEqual((root / "calls").read_text().splitlines(), expected)


if __name__ == "__main__":
    unittest.main()
