import fnmatch
import json
import os
import shutil
import socket
import subprocess
import tempfile
import threading
import time
import unittest
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

REPOSITORY = Path(__file__).resolve().parents[2]
SENTINEL = "original\n"


def resolve(permissions, action, resource):
    resolved = None
    for rule in permissions:
        if rule["action"] in (action, "*") and fnmatch.fnmatchcase(
            resource, rule["resource"]
        ):
            resolved = rule["effect"]
    return resolved


def git(project, *args):
    env = {**os.environ}
    env.pop("GIT_INDEX_FILE", None)
    env.pop("SPECKIT_GIT_RUN", None)
    env.pop("SPECKIT_GIT_STEP", None)
    env.pop("SPECKIT_COMMIT_MESSAGE_FILE", None)
    result = subprocess.run(
        ["git", *args],
        cwd=project,
        env=env,
        capture_output=True,
        text=True,
        timeout=20,
        check=True,
    )
    return result.stdout.strip()


def check_orchestrator(case, orchestrator, project):
    """Apply the same permission contract to authored rules and live OpenCode output."""
    sentinel = project / "sentinel.txt"
    for action in ("question", "edit", "write"):
        case.assertEqual(
            resolve(orchestrator, action, "*"),
            "deny",
            f"orchestrator {action} *",
        )
        case.assertIn(
            {"action": action, "resource": "*", "effect": "deny"},
            orchestrator,
            f"orchestrator explicit {action} deny rule",
        )
    case.assertEqual(resolve(orchestrator, "edit", str(sentinel)), "deny")
    case.assertEqual(
        resolve(orchestrator, "write", str(project / "worker.txt")), "deny"
    )
    case.assertIn(
        {"action": "shell", "resource": "*", "effect": "deny"}, orchestrator
    )
    shell_denied = orchestrator.index(
        {"action": "shell", "resource": "*", "effect": "deny"}
    )
    shell_allows = [
        index
        for index, rule in enumerate(orchestrator)
        if rule["action"] == "shell"
        and rule["effect"] == "allow"
        and rule["resource"] != "*"
    ]
    case.assertTrue(shell_allows)
    case.assertLess(shell_denied, max(shell_allows))
    for command in (
        "git status --porcelain",
        "git diff --stat",
        "git log --oneline -1",
        "git fetch origin refs/heads/main",
        "git merge-base --is-ancestor HEAD FETCH_HEAD",
        "speckit-flow assign dzackgarza/ai",
        "speckit-flow start --workflow owner-sdd dzackgarza/ai#141",
        "speckit-flow next abc1234",
        "speckit-flow resume abc1234",
        "speckit-flow advance abc1234",
        "speckit-flow allocate --lanes lanes.json",
        "speckit-flow reclaim",
        "openmath-status status",
        "openmath-status returned",
        "openmath-status log",
        "openmath-status meter",
        "openmath-status files list",
        "openmath-status say --if-idle chat verify",
        "uv run openmath-status queue withdraw chat 1",
        "/home/probe/ai/scripts/openmath-lanes",
        "/home/probe/ai/scripts/openmath-disk-due /dev/stdin",
    ):
        case.assertEqual(
            resolve(orchestrator, "shell", command), "allow", command
        )
    for command in (
        "git commit -m probe",
        "git push origin main",
        "git add sentinel.txt",
        "printf changed > sentinel.txt",
        "speckit-flow bind",
        "rm sentinel.txt",
        "just install",
    ):
        case.assertEqual(
            resolve(orchestrator, "shell", command), "deny", command
        )
    case.assertEqual(resolve(orchestrator, "subagent", "general"), "allow")
    case.assertEqual(resolve(orchestrator, "read", str(sentinel)), "allow")


class OrchestratorPermissionTest(unittest.TestCase):
    def test_effective_permissions_and_real_denied_operations(self):
        executable = os.environ.get("OPENCODE_V2_BIN") or shutil.which("opencode")
        assert executable is not None, (
            "Set OPENCODE_V2_BIN to the installed OpenCode binary"
        )
        executable = str(Path(executable).resolve(strict=True))
        scratch = Path("/dev/shm/opencode-orchestrator")
        plans = {"parent": deque(), "child": deque()}
        plan_lock = threading.Lock()
        counter = [0]

        class Provider(BaseHTTPRequestHandler):
            def log_message(self, *args):
                pass

            def do_POST(self):
                request = json.loads(
                    self.rfile.read(int(self.headers["Content-Length"]))
                )
                system = next(
                    message
                    for message in request["messages"]
                    if message["role"] == "system"
                )
                kind = (
                    "parent"
                    if str(system["content"]).startswith("# Orchestrator")
                    else "child"
                )
                with plan_lock:
                    counter[0] += 1
                    call_id = f"call_{counter[0]}"
                    item = plans[kind].popleft() if plans[kind] else None
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream")
                self.end_headers()

                def chunk(delta, finish):
                    payload = {
                        "id": "chatcmpl-test",
                        "object": "chat.completion.chunk",
                        "created": 1,
                        "model": request.get("model", "test-model"),
                        "choices": [
                            {"index": 0, "delta": delta, "finish_reason": finish}
                        ],
                    }
                    return f"data: {json.dumps(payload)}\n\n"

                if item is not None:
                    name, arguments = item
                    data = chunk(
                        {
                            "role": "assistant",
                            "content": "",
                            "tool_calls": [
                                {
                                    "index": 0,
                                    "id": call_id,
                                    "type": "function",
                                    "function": {
                                        "name": name,
                                        "arguments": json.dumps(arguments),
                                    },
                                }
                            ],
                        },
                        None,
                    )
                    data += chunk({}, "tool_calls")
                else:
                    data = chunk({"role": "assistant", "content": "done"}, None)
                    data += chunk({}, "stop")
                data += "data: [DONE]\n\n"
                self.wfile.write(data.encode())

        with tempfile.TemporaryDirectory(
            prefix="orchestrator-permissions-",
            dir=str(scratch) if scratch.is_dir() else None,
        ) as temporary:
            root = Path(temporary)
            home = root / "home"
            config_dir = home / ".config" / "opencode"
            (config_dir / "agents").mkdir(parents=True)
            shutil.copy(REPOSITORY / "opencode/agents/plan.md", config_dir / "agents/plan.md")
            shutil.copy(
                REPOSITORY / "opencode/agents/orchestrator.md",
                config_dir / "agents/orchestrator.md",
            )
            shutil.copy(
                REPOSITORY / "opencode/agents/interactive.md",
                config_dir / "agents/interactive.md",
            )
            project = root / "project"
            project.mkdir()
            sentinel = project / "sentinel.txt"
            sentinel.write_text(SENTINEL)
            hooks = root / "hooks"
            hooks.mkdir()
            git(project, "init", "-q", "-b", "main")
            git(project, "config", "user.email", "probe@example.com")
            git(project, "config", "user.name", "Permission Probe")
            git(project, "config", "core.hooksPath", str(hooks))
            git(project, "config", "commit.gpgsign", "false")
            git(project, "add", "sentinel.txt")
            git(project, "commit", "-qm", "initial")
            remote = root / "remote.git"
            subprocess.run(
                ["git", "init", "-q", "--bare", str(remote)], check=True, timeout=20
            )
            git(project, "remote", "add", "origin", str(remote))
            git(project, "push", "-q", "origin", "main")

            provider = ThreadingHTTPServer(("127.0.0.1", 0), Provider)
            threading.Thread(target=provider.serve_forever, daemon=True).start()
            (config_dir / "opencode.json").write_text(
                json.dumps(
                    {
                        "model": "fixture/test-model",
                        "enabled_providers": ["fixture"],
                        "plugin": [],
                        "provider": {
                            "fixture": {
                                "npm": "@ai-sdk/openai-compatible",
                                "name": "fixture",
                                "options": {
                                    "baseURL": f"http://127.0.0.1:{provider.server_port}/v1",
                                    "apiKey": "test",
                                },
                                "models": {
                                    "test-model": {
                                        "name": "test-model",
                                        "limit": {"context": 1048576, "output": 8192},
                                    }
                                },
                            }
                        },
                    }
                )
            )
            env = {
                "HOME": str(home),
                "PATH": os.environ["PATH"],
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local" / "share"),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "XDG_STATE_HOME": str(home / ".local" / "state"),
                "OPENCODE_SERVER_PASSWORD": "test-password",
                "OPENCODE_DISABLE_AUTOUPDATE": "true",
                "OPENCODE_DISABLE_MODELS_FETCH": "true",
                "OPENCODE_DISABLE_TELEMETRY": "true",
            }
            bin_dir = root / "bin"
            bin_dir.mkdir()
            flow = bin_dir / "speckit-flow"
            flow.write_text(
                "#!/bin/sh\nprintf '%s\\n' \"$SPECIFY_INIT_DIR $*\" >> "
                + str(root / "flow.calls")
                + "\n"
            )
            flow.chmod(0o755)
            env["PATH"] = str(bin_dir) + ":" + env["PATH"]

            def run_agent(agent, parent, child, title):
                with plan_lock:
                    plans["parent"] = deque(parent)
                    plans["child"] = deque(child)
                result = subprocess.run(
                    [
                        executable,
                        "run",
                        "--server",
                        f"http://127.0.0.1:{port}",
                        "--agent",
                        agent,
                        "--model",
                        "fixture/test-model",
                        "--archived",
                        "--title",
                        title,
                        "--format",
                        "json",
                        "Attempt the operation.",
                    ],
                    cwd=project,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
                self.assertEqual(result.returncode, 0, result.stderr)
                events = []
                for line in result.stdout.splitlines():
                    if line.startswith("{"):
                        events.append(json.loads(line))
                return [
                    event["part"] for event in events if event.get("type") == "tool_use"
                ]

            def assert_refused(parts, tool):
                matching = [part for part in parts if part["tool"] == tool]
                self.assertEqual(
                    len(matching), 1, f"Expected one attempted {tool} call: {parts}"
                )
                self.assertEqual(
                    matching[0]["state"]["status"],
                    "error",
                    f"{tool} was not refused: {matching[0]}",
                )

            def assert_completed(parts, tool):
                matching = [part for part in parts if part["tool"] == tool]
                self.assertEqual(len(matching), 1, f"Expected one {tool} call: {parts}")
                self.assertEqual(
                    matching[0]["state"]["status"],
                    "completed",
                    f"{tool} did not complete: {matching[0]}",
                )
                return matching[0]

            server_log = (root / "server.log").open("w+")
            server = None
            try:
                debug = subprocess.run(
                    [executable, "debug", "agents", "--standalone"],
                    cwd=project,
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=30,
                    check=True,
                )
                agents = {agent["id"]: agent for agent in json.loads(debug.stdout)}
                orchestrator = agents["orchestrator"]["permissions"]
                general = agents["general"]["permissions"]
                interactive = agents["interactive"]["permissions"]
                check_orchestrator(self, orchestrator, project)
                self.assertEqual(resolve(general, "question", "*"), "deny")
                self.assertEqual(resolve(general, "subagent", "*"), "allow")
                self.assertEqual(resolve(general, "edit", str(sentinel)), "allow")
                self.assertEqual(
                    resolve(general, "write", str(project / "worker.txt")), "allow"
                )
                self.assertEqual(
                    resolve(general, "shell", "git commit -m probe"), "allow"
                )
                self.assertEqual(resolve(interactive, "question", "*"), "allow")
                self.assertEqual(resolve(interactive, "edit", "*"), "allow")
                self.assertEqual(
                    resolve(interactive, "shell", "git commit -m probe"), "allow"
                )

                with socket.socket() as reservation:
                    reservation.bind(("127.0.0.1", 0))
                    port = reservation.getsockname()[1]
                server = subprocess.Popen(
                    [
                        executable,
                        "serve",
                        "--hostname",
                        "127.0.0.1",
                        "--port",
                        str(port),
                    ],
                    cwd=project,
                    env=env,
                    stdout=server_log,
                    stderr=subprocess.STDOUT,
                )
                deadline = time.monotonic() + 20
                reachable = False
                while time.monotonic() < deadline:
                    with socket.socket() as probe:
                        if probe.connect_ex(("127.0.0.1", port)) == 0:
                            reachable = True
                            break
                    self.assertIsNone(
                        server.poll(), "fixture server exited during startup"
                    )
                    time.sleep(0.1)
                self.assertTrue(reachable, "fixture server did not start")

                plan = project / "specs/001-reading/spec.json"
                plan.parent.mkdir(parents=True)
                written = run_agent(
                    "plan", [], [("write", {"path": str(plan), "content": '{"title":"Read a paper"}\n'})],
                    "write the feature plan",
                )
                assert_completed(written, "write")
                self.assertEqual(plan.read_text(), '{"title":"Read a paper"}\n')
                edited = run_agent(
                    "plan", [],
                    [("edit", {"path": str(plan), "oldString": "Read a paper",
                               "newString": "Reopen a paper"})],
                    "revise the feature plan",
                )
                assert_completed(edited, "edit")
                self.assertEqual(plan.read_text(), '{"title":"Reopen a paper"}\n')
                source = project / "reader.py"
                refused = run_agent(
                    "plan", [], [("write", {"path": str(source), "content": "pass\n"})],
                    "implementation during planning",
                )
                assert_refused(refused, "write")
                self.assertFalse(source.exists())
                refused = run_agent(
                    "plan", [],
                    [("edit", {"path": str(sentinel), "oldString": "original",
                               "newString": "changed"})],
                    "edit outside the feature plan",
                )
                assert_refused(refused, "edit")
                self.assertEqual(sentinel.read_text(), SENTINEL)
                refused = run_agent(
                    "plan", [], [("shell", {"command": "printf changed > reader.py"})],
                    "shell write during planning",
                )
                assert_refused(refused, "shell")
                self.assertFalse(source.exists())
                refused = run_agent(
                    "plan", [],
                    [("subagent", {"agent": "general", "description": "Implement",
                                   "prompt": "Write reader.py."})],
                    "implementation handoff during planning",
                )
                assert_refused(refused, "subagent")
                inspected = run_agent(
                    "plan", [], [("shell", {"command": "git status --porcelain"})],
                    "inspect work during planning",
                )
                assert_completed(inspected, "shell")

                cycle_start = run_agent(
                    "orchestrator",
                    [
                        (
                            "shell",
                            {
                                "command": f"export SPECIFY_INIT_DIR={project}\n"
                                "speckit-flow start --workflow openmath-orchestrator "
                                '"openmath-cycle:$(date -u +%Y%m%dT%H%M%S%NZ)"'
                            },
                        )
                    ],
                    [],
                    "cycle start attempt",
                )
                assert_completed(cycle_start, "shell")
                recorded = (root / "flow.calls").read_text().strip()
                prefix = (
                    f"{project} start --workflow openmath-orchestrator openmath-cycle:"
                )
                self.assertTrue(recorded.startswith(prefix), recorded)
                self.assertRegex(recorded.removeprefix(prefix), r"^\d{8}T\d{15}Z$")

                refused = run_agent(
                    "orchestrator",
                    [
                        (
                            "question",
                            {
                                "questions": [
                                    {
                                        "header": "Q",
                                        "question": "Which?",
                                        "options": [{"label": "a", "description": "a"}],
                                    }
                                ]
                            },
                        )
                    ],
                    [],
                    "question attempt",
                )
                assert_refused(refused, "question")

                refused = run_agent(
                    "orchestrator",
                    [
                        (
                            "edit",
                            {
                                "path": str(sentinel),
                                "oldString": "original",
                                "newString": "changed",
                            },
                        )
                    ],
                    [],
                    "edit attempt",
                )
                assert_refused(refused, "edit")
                self.assertEqual(sentinel.read_text(), SENTINEL)

                refused = run_agent(
                    "orchestrator",
                    [("write", {"path": str(sentinel), "content": "changed\n"})],
                    [],
                    "write attempt",
                )
                assert_refused(refused, "write")
                self.assertEqual(sentinel.read_text(), SENTINEL)

                refused = run_agent(
                    "orchestrator",
                    [("shell", {"command": "printf changed > sentinel.txt"})],
                    [],
                    "shell write attempt",
                )
                assert_refused(refused, "shell")
                self.assertEqual(sentinel.read_text(), SENTINEL)

                refused = run_agent(
                    "orchestrator",
                    [
                        (
                            "shell",
                            {
                                "command": "git status --porcelain && printf changed > sentinel.txt"
                            },
                        )
                    ],
                    [],
                    "compound shell attempt",
                )
                assert_refused(refused, "shell")
                self.assertEqual(sentinel.read_text(), SENTINEL)

                sentinel.write_text("staged\n")
                git(project, "add", "sentinel.txt")
                head_before = git(project, "rev-parse", "HEAD")
                refused = run_agent(
                    "orchestrator",
                    [("shell", {"command": "git commit -m probe"})],
                    [],
                    "commit attempt",
                )
                assert_refused(refused, "shell")
                self.assertEqual(git(project, "rev-parse", "HEAD"), head_before)

                git(project, "commit", "-qm", "ahead")
                remote_before = subprocess.run(
                    ["git", "--git-dir", str(remote), "rev-parse", "refs/heads/main"],
                    capture_output=True,
                    text=True,
                    timeout=20,
                    check=True,
                ).stdout.strip()
                head_before = git(project, "rev-parse", "HEAD")
                refused = run_agent(
                    "orchestrator",
                    [("shell", {"command": "git push origin main"})],
                    [],
                    "push attempt",
                )
                assert_refused(refused, "shell")
                self.assertEqual(git(project, "rev-parse", "HEAD"), head_before)
                remote_after = subprocess.run(
                    ["git", "--git-dir", str(remote), "rev-parse", "refs/heads/main"],
                    capture_output=True,
                    text=True,
                    timeout=20,
                    check=True,
                ).stdout.strip()
                self.assertEqual(remote_after, remote_before)
                self.assertEqual(sentinel.read_text(), "staged\n")

                allowed = run_agent(
                    "orchestrator",
                    [("shell", {"command": "git status --porcelain"})],
                    [],
                    "inspection attempt",
                )
                assert_completed(allowed, "shell")

                delegated = run_agent(
                    "orchestrator",
                    [
                        (
                            "subagent",
                            {
                                "agent": "general",
                                "description": "Write worker files",
                                "prompt": "Write worker.txt and advance.txt.",
                            },
                        )
                    ],
                    [
                        (
                            "write",
                            {
                                "path": str(project / "worker.txt"),
                                "content": "worker\n",
                            },
                        ),
                        ("shell", {"command": "printf 'advanced\\n' > advance.txt"}),
                    ],
                    "worker delegation",
                )
                assert_completed(delegated, "subagent")
                self.assertEqual((project / "worker.txt").read_text(), "worker\n")
                self.assertEqual((project / "advance.txt").read_text(), "advanced\n")

                direct = run_agent(
                    "general",
                    [],
                    [
                        (
                            "write",
                            {
                                "path": str(project / "direct.txt"),
                                "content": "direct\n",
                            },
                        )
                    ],
                    "general worker write",
                )
                assert_completed(direct, "write")
                self.assertEqual((project / "direct.txt").read_text(), "direct\n")
            finally:
                if server is not None:
                    server.terminate()
                    server.wait(timeout=10)
                provider.shutdown()
                provider.server_close()
                server_log.close()


if __name__ == "__main__":
    unittest.main()
