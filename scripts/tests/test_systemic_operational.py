import fnmatch
import importlib.machinery
import importlib.util
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
import unittest
import yaml
from collections import deque
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))

import native_operations as no
import systemic_investigation as si

REPOSITORY = Path(__file__).resolve().parents[2]
SESSION = "ses_d87057280ffeX3NysMA50wKsMM"
LEGACY_ROOTS = (SESSION, "ses_d86ada621ffeaIEjkiTTj5JilP")
ENV_NAMES = (
    "GIT_INDEX_FILE",
    "SPECKIT_GIT_RUN",
    "SPECKIT_GIT_STEP",
    "SPECKIT_COMMIT_MESSAGE_FILE",
)


def clean_env():
    env = {
        **os.environ,
        "GIT_CONFIG_GLOBAL": "/dev/null",
        "GIT_CONFIG_SYSTEM": "/dev/null",
    }
    for name in ENV_NAMES:
        env.pop(name, None)
    return env


def git(project, *args):
    result = subprocess.run(
        ["git", *args],
        cwd=project,
        env=clean_env(),
        capture_output=True,
        text=True,
        timeout=20,
        check=True,
    )
    return result.stdout.strip()


def load_module(name, path):
    loader = importlib.machinery.SourceFileLoader(name, str(path))
    spec = importlib.util.spec_from_loader(name, loader)
    module = importlib.util.module_from_spec(spec)
    sys.modules[name] = module
    loader.exec_module(module)
    return module


def resolve(permissions, action, resource):
    resolved = None
    for rule in permissions:
        if rule["action"] in (action, "*") and fnmatch.fnmatchcase(resource, rule["resource"]):
            resolved = rule["effect"]
    return resolved


def children(count):
    return tuple(
        si.CompletedChildResult(
            locator=si.EvidenceLocator(f"outcome session {SESSION} child {index}"),
            unprocessed=True,
        )
        for index in range(count)
    )


def effective(agent, action, resolved):
    return si.EffectiveAgent(
        agent=agent,
        action=action,
        resolved=resolved,
        matched_action="*",
        later_matching_denials=(),
    )


def configuration(question_resolved="allow", edit_resolved="allow", general_resolved="deny"):
    denials = ()
    if question_resolved == "deny":
        denials = (si.PermissionRule(action="question", resource="*", effect="deny"),)
    return si.EffectiveConfiguration(
        locator=si.EvidenceLocator("opencode debug agents effective permissions"),
        orchestrator_question=si.EffectiveAgent(
            agent="orchestrator",
            action="question",
            resolved=question_resolved,
            matched_action="*",
            later_matching_denials=denials,
        ),
        orchestrator_edit=effective("orchestrator", "edit", edit_resolved),
        general_question=si.EffectiveAgent(
            agent="general",
            action="question",
            resolved=general_resolved,
            matched_action="question",
            later_matching_denials=(),
        ),
    )


def incident(action="question", incident_id="dzackgarza/ai#141-f1", child_count=6):
    results = children(child_count)
    return si.IncidentEvidence(
        incident=si.StableWorkUnitId(incident_id),
        invocation=si.ToolInvocation(
            record_type="session_part",
            session_id=si.SessionId(SESSION),
            action=action,
            locator=si.EvidenceLocator(f"session_part {action} invocation in {SESSION}"),
        ),
        outcome=si.ModalOutcome(
            record_type="session_v2",
            unattended=True,
            modal=True,
            completed_children=results,
        ),
        completed_child_results=results,
    )


def native_command(argv=("speckit-flow", "advance"), seconds=60):
    return no.NativeCommand(
        argv=argv,
        expected_result=no.EvidenceLocator("expected stage result"),
        result_log=no.EvidenceLocator("advance result log"),
        bound=no.ProcessBound(seconds=seconds, source="focused-default"),
    )


def occurrence():
    contract = no.InitialImplementationContract(
        orientation=no.Orientation(
            receipt=no.EvidenceLocator("orientation receipt"),
            layout_inspected=True,
            governing_documents_read=True,
            markdown_paths_scanned=True,
            unfamiliar_files_opened=True,
            relevant_documents_read=True,
        ),
        owner_surface=no.RepositoryPath("scripts"),
        assigned_paths=(no.RepositoryPath("scripts/speckit-flow"),),
        advance=native_command(),
    )
    return no.NativeOccurrence(
        run=no.RunId("abc123"),
        occurrence=no.OccurrenceId("execute"),
        holder=no.SessionId("ses_holder000000001"),
        parent=no.SessionId("ses_parent000000001"),
        checkout=no.CheckoutPath(Path("/tmp/systemic-fixture")),
        operation=contract,
        recovery=no.NextRoute(run=no.RunId("abc123")),
    )


def turn(state="running", repeated=False):
    return no.TurnObservation(
        state=state,
        orientation_complete=True,
        owner_surface_inspected=True,
        scoped_writes_used=1,
        advance_attempted=False,
        repeated_or_unrelated_activity=repeated,
        result=None,
        blocker=None,
    )


def step_ids(steps):
    found = []
    for step in steps or []:
        if isinstance(step, dict):
            if isinstance(step.get("id"), str):
                found.append(step["id"])
            for key in ("steps", "then"):
                found.extend(step_ids(step.get(key)))
    return found


def migration_receipt(unfinished=0, decision="enable-general-timer"):
    return {
        "decision": decision,
        "old_roots_inactive_and_archived": True,
        "unfinished_owned_automations": unfinished,
        "returns_consumed_or_replacements_live": True,
        "attended_unrelated_active_work_preserved": True,
        "source_preserved": True,
        "dispositions": [],
    }


class SystemicOperationalAcceptanceTest(unittest.TestCase):
    def test_original_f1_to_f5_consumers(self):
        scratch = Path("/dev/shm/opencode-orchestrator")
        with tempfile.TemporaryDirectory(
            prefix="systemic-operational-",
            dir=str(scratch) if scratch.is_dir() else None,
        ) as temporary:
            root = Path(temporary)
            claim_question = si.PermissionAdmittedAction(agent="orchestrator", action="question")
            claim_edit = si.PermissionAdmittedAction(agent="orchestrator", action="edit")
            owner = si.HarnessPermissionOwner()
            f1 = si.observe_permission_admission(incident(), configuration(), claim_question, owner)
            self.assertIsInstance(f1, si.F1MechanicalMatch)
            self.assertEqual(f1.conclusion, claim_question)
            denied_f1 = si.observe_permission_admission(
                incident(),
                configuration(question_resolved="deny"),
                claim_question,
                owner,
            )
            self.assertEqual(denied_f1, si.PredicateUnsettled(reason="conflicting"))
            f2 = si.observe_permission_admission(
                incident(action="edit", incident_id="dzackgarza/ai#141-f2", child_count=2),
                configuration(),
                claim_edit,
                owner,
            )
            self.assertIsInstance(f2, si.F2MechanicalMatch)
            denied_f2 = si.observe_permission_admission(
                incident(action="edit", incident_id="dzackgarza/ai#141-f2", child_count=2),
                configuration(edit_resolved="deny"),
                claim_edit,
                owner,
            )
            self.assertEqual(denied_f2, si.PredicateUnsettled(reason="conflicting"))

            graph = yaml.safe_load((REPOSITORY / "spec-kit/workflows/systemic-investigation.yml").read_text())
            self.assertEqual(graph["workflow"]["id"], "systemic-investigation")
            graph_steps = step_ids(graph["steps"])
            for step_id in (
                "intake",
                "isolate-root-cause",
                "commission-owner",
                "verify-enforcement",
            ):
                self.assertIn(step_id, graph_steps)

            ready = no.evaluate_migration(
                no.LegacyMigrationInventory(
                    roots=(
                        no.SessionId(LEGACY_ROOTS[0]),
                        no.SessionId(LEGACY_ROOTS[1]),
                    ),
                    old_roots_inactive_and_archived=True,
                    returns_consumed_or_replacements_live=True,
                    unfinished_owned_automations=0,
                    attended_unrelated_active_work_preserved=True,
                    source_preserved=True,
                )
            )
            self.assertIsInstance(ready, no.EnableGeneralTimer)
            self.assertEqual(ready.kind, "enable-general-timer")
            blocked = no.evaluate_migration(
                no.LegacyMigrationInventory(
                    roots=(
                        no.SessionId(LEGACY_ROOTS[0]),
                        no.SessionId(LEGACY_ROOTS[0]),
                    ),
                    old_roots_inactive_and_archived=True,
                    returns_consumed_or_replacements_live=True,
                    unfinished_owned_automations=1,
                    attended_unrelated_active_work_preserved=True,
                    source_preserved=True,
                )
            )
            self.assertIsInstance(blocked, no.PreserveLegacyMigration)

            installer = load_module(
                "install_delivered_source_operational",
                REPOSITORY / "scripts/install-delivered-source",
            )
            tasks_text = (REPOSITORY / "specs/049-systemic-issue-investigation/tasks.md").read_text()
            delivered = set()
            for paths_line in re.findall(r"### Unit [1-7]: T00[1-7]\nPaths: ([^\n]+)", tasks_text):
                delivered.update(path.strip() for path in paths_line.split(",") if path.strip())
            delivered.update(
                (
                    "scripts/repository-issue-cycle-reap",
                    "scripts/tests/test_repository_issue_cycle.py",
                    "scripts/install-delivered-source",
                    "scripts/tests/test_install_delivered_source.py",
                    "scripts/tests/test_systemic_operational.py",
                    "spec-kit/workflows/README.md",
                    "opencode/scripts/build_config.py",
                    "scripts/tests/test_publication_config_boundary.py",
                )
            )
            self.assertTrue(delivered <= installer.SCOPED, sorted(delivered - installer.SCOPED))

            author = root / "author"
            author.mkdir()
            with self.assertRaises(ValueError):
                installer.require_migration_ready(author)
            receipt_path = author / installer.MIGRATION_RECEIPT
            receipt_path.parent.mkdir(parents=True)
            receipt_path.write_text(json.dumps(migration_receipt()) + "\n")
            installer.require_migration_ready(author)
            receipt_path.write_text(json.dumps(migration_receipt(unfinished=1)) + "\n")
            with self.assertRaises(ValueError):
                installer.require_migration_ready(author)
            receipt_path.write_text(json.dumps(migration_receipt(decision="preserve-legacy-migration")) + "\n")
            with self.assertRaises(ValueError):
                installer.require_migration_ready(author)

            occ = occurrence()
            continued = no.evaluate_initial_implementation(no.OperationObservation(occurrence=occ, turn=turn(state="running", repeated=True)))
            self.assertIsInstance(continued, no.ReclaimExhausted)
            self.assertTrue(continued.interrupt_live_turn)
            self.assertTrue(continued.preserve_source_and_native_evidence)
            silent = no.evaluate_initial_implementation(no.OperationObservation(occurrence=occ, turn=turn(state="ended")))
            self.assertIsInstance(silent, no.ReclaimExhausted)
            self.assertFalse(silent.interrupt_live_turn)
            exact_job = no.ActualJob(
                session_id=occ.holder,
                run=occ.run,
                occurrence=occ.occurrence,
                kind="native",
                status="running",
                operation=native_command(),
                elapsed_seconds=10,
            )
            in_bound = no.evaluate_initial_implementation(no.OperationObservation(occurrence=occ, turn=turn(), actual_job=exact_job))
            self.assertIsInstance(in_bound, no.PreserveInBound)
            wrong_job = no.ActualJob(
                session_id=occ.holder,
                run=occ.run,
                occurrence=occ.occurrence,
                kind="native",
                status="running",
                operation=native_command(argv=("speckit-flow", "next")),
                elapsed_seconds=10,
            )
            wrong = no.evaluate_initial_implementation(no.OperationObservation(occurrence=occ, turn=turn(), actual_job=wrong_job))
            self.assertIsInstance(wrong, no.ReclaimExhausted)

            repo = root / "repo"
            repo.mkdir()
            git(repo, "init", "-q", "-b", "main")
            git(repo, "config", "user.email", "probe@example.com")
            git(repo, "config", "user.name", "Permission Probe")
            (repo / "sentinel.txt").write_text("original\n")
            git(repo, "add", "sentinel.txt")
            git(repo, "commit", "-qm", "initial")
            snippet = (
                "import importlib.machinery, importlib.util, sys\n"
                f"sys.path.insert(0, {str(REPOSITORY / 'scripts')!r})\n"
                f"loader = importlib.machinery.SourceFileLoader('speckit_flow_operational', {str(REPOSITORY / 'scripts/speckit-flow')!r})\n"
                "spec = importlib.util.spec_from_loader('speckit_flow_operational', loader)\n"
                "module = importlib.util.module_from_spec(spec)\n"
                "sys.modules['speckit_flow_operational'] = module\n"
                "loader.exec_module(module)\n"
                "module.require_native_main('speckit-flow start fixture', lambda: True)\n"
            )
            on_main = subprocess.run(
                [sys.executable, "-c", snippet],
                cwd=repo,
                env=clean_env(),
                capture_output=True,
                text=True,
                timeout=30,
            )
            self.assertEqual(on_main.returncode, 0, on_main.stdout + on_main.stderr)
            git(repo, "checkout", "-q", "--detach", "HEAD")
            detached = subprocess.run(
                [sys.executable, "-c", snippet],
                cwd=repo,
                env=clean_env(),
                capture_output=True,
                text=True,
                timeout=30,
            )
            self.assertNotEqual(detached.returncode, 0, detached.stdout + detached.stderr)
            git(repo, "checkout", "-q", "main")

            orchestrator_graph = (REPOSITORY / "spec-kit/workflows/openmath-orchestrator.yml").read_text()
            coordinate_graph = (REPOSITORY / "spec-kit/workflows/coordinate-workstream.yml").read_text()
            self.assertNotIn("none_due", orchestrator_graph)
            self.assertNotIn("low_disk", orchestrator_graph)
            self.assertNotIn("low_disk", coordinate_graph)
            self.assertIn("environment_failure", coordinate_graph)
            workflows_readme = (REPOSITORY / "spec-kit/workflows/README.md").read_text()
            self.assertIn("systemic-investigation", workflows_readme)
            self.assertIn("repository-issue-cycle.timer", workflows_readme)
            self.assertIn("assert-migrated", workflows_readme)
            self.assertIn("scripts/repository-issue-cycle-reap", workflows_readme)

            executable = os.environ.get("OPENCODE_V2_BIN") or shutil.which("opencode")
            self.assertIsNotNone(executable, "Set OPENCODE_V2_BIN to the installed OpenCode binary")
            executable = str(Path(executable).resolve(strict=True))
            plans = {"parent": deque(), "child": deque()}
            plan_lock = threading.Lock()

            class Provider(BaseHTTPRequestHandler):
                def log_message(self, *args):
                    pass

                def do_POST(self):
                    request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                    names = [tool.get("function", {}).get("name") for tool in request.get("tools") or []]
                    kind = "parent" if "subagent" in names else "child"
                    with plan_lock:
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
                            "choices": [{"index": 0, "delta": delta, "finish_reason": finish}],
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
                                        "id": "call_0",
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

            home = root / "home"
            config_dir = home / ".config" / "opencode"
            (config_dir / "agents").mkdir(parents=True)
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
            sentinel.write_text("original\n")
            provider = ThreadingHTTPServer(("127.0.0.1", 0), Provider)
            self.addCleanup(provider.server_close)
            self.addCleanup(provider.shutdown)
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
                return [event["part"] for event in events if event.get("type") == "tool_use"]

            def assert_refused(parts, tool):
                matching = [part for part in parts if part["tool"] == tool]
                self.assertEqual(len(matching), 1, f"Expected one attempted {tool} call: {parts}")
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
            for action in ("question", "edit", "write"):
                self.assertEqual(
                    resolve(orchestrator, action, "*"),
                    "deny",
                    f"orchestrator {action} *",
                )
                self.assertIn({"action": action, "resource": "*", "effect": "deny"}, orchestrator)
            self.assertEqual(resolve(orchestrator, "shell", "*"), "deny")
            self.assertEqual(resolve(orchestrator, "shell", "git status --porcelain"), "allow")
            self.assertEqual(resolve(orchestrator, "shell", "git commit -m probe"), "deny")
            self.assertEqual(resolve(orchestrator, "subagent", "general"), "allow")
            self.assertEqual(resolve(general, "question", "*"), "deny")
            self.assertEqual(resolve(general, "edit", str(sentinel)), "allow")
            self.assertEqual(resolve(interactive, "question", "*"), "allow")
            self.assertEqual(resolve(interactive, "edit", "*"), "allow")

            with socket.socket() as reservation:
                reservation.bind(("127.0.0.1", 0))
                port = reservation.getsockname()[1]
            server_log = (root / "server.log").open("w+")
            self.addCleanup(server_log.close)
            server = subprocess.Popen(
                [executable, "serve", "--hostname", "127.0.0.1", "--port", str(port)],
                cwd=project,
                env=env,
                stdout=server_log,
                stderr=subprocess.STDOUT,
            )

            def stop_server():
                if server.poll() is None:
                    server.terminate()
                    server.wait(timeout=10)

            self.addCleanup(stop_server)
            deadline = time.monotonic() + 20
            reachable = False
            while time.monotonic() < deadline:
                with socket.socket() as probe:
                    if probe.connect_ex(("127.0.0.1", port)) == 0:
                        reachable = True
                        break
                self.assertIsNone(server.poll(), "fixture server exited during startup")
                time.sleep(0.1)
            self.assertTrue(reachable, "fixture server did not start")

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
            self.assertEqual(sentinel.read_text(), "original\n")

            delegated = run_agent(
                "orchestrator",
                [
                    (
                        "subagent",
                        {
                            "agent": "general",
                            "description": "Write worker files",
                            "prompt": "Write worker.txt.",
                        },
                    )
                ],
                [
                    (
                        "write",
                        {"path": str(project / "worker.txt"), "content": "worker\n"},
                    )
                ],
                "worker delegation",
            )
            assert_completed(delegated, "subagent")
            self.assertEqual((project / "worker.txt").read_text(), "worker\n")


if __name__ == "__main__":
    unittest.main()
