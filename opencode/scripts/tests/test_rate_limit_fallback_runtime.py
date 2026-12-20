"""Exercise the installed fallback configuration against the native V2 session API."""

import base64
import json
import os
import secrets
import shutil
import socket
import subprocess
import tempfile
import threading
import time
import unittest
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

OPENCODE = Path(__file__).resolve().parents[2]
REPO = OPENCODE.parent
ANSWER = "fallback integration answer"


class RateLimitFallbackRuntimeTest(unittest.TestCase):
    def test_recovered_session_uses_ordered_whitelist(self) -> None:
        source = OPENCODE / "configs/rate-limit-fallback.json"
        chain = json.loads(source.read_text())["fallback_models"]
        first = chain[:3]
        calls: list[str] = []

        class Provider(BaseHTTPRequestHandler):
            def do_POST(self) -> None:
                request = json.loads(
                    self.rfile.read(int(self.headers["Content-Length"]))
                )
                provider = self.path.split("/")[1]
                model = request["model"]
                selected = f"{provider}/{model}"
                calls.append(selected)
                if selected != first[-1]:
                    status, message, kind = (
                        (
                            402,
                            "Add usage credits or subscribe and save up to 66%",
                            "insufficient_quota",
                        )
                        if selected == first[0]
                        else (429, "Rate limit exceeded", "rate_limit_error")
                    )
                    data = json.dumps(
                        {"error": {"message": message, "type": kind}}
                    ).encode()
                    self.send_response(status)
                    self.send_header("Content-Type", "application/json")
                    self.send_header("Content-Length", str(len(data)))
                    self.end_headers()
                    self.wfile.write(data)
                    return
                self.send_response(200)
                self.send_header("Content-Type", "text/event-stream")
                self.end_headers()
                response = {
                    "id": "resp-test",
                    "object": "response",
                    "created_at": 1,
                    "model": model,
                    "status": "in_progress",
                    "output": [],
                }
                events = [
                    (
                        "response.created",
                        {
                            "type": "response.created",
                            "response": response,
                            "sequence_number": 0,
                        },
                    ),
                    (
                        "response.output_item.added",
                        {
                            "type": "response.output_item.added",
                            "output_index": 0,
                            "item": {
                                "id": "msg-test",
                                "type": "message",
                                "role": "assistant",
                                "status": "in_progress",
                                "content": [],
                            },
                            "sequence_number": 1,
                        },
                    ),
                    (
                        "response.content_part.added",
                        {
                            "type": "response.content_part.added",
                            "item_id": "msg-test",
                            "output_index": 0,
                            "content_index": 0,
                            "part": {"type": "output_text", "text": ""},
                            "sequence_number": 2,
                        },
                    ),
                    (
                        "response.output_text.delta",
                        {
                            "type": "response.output_text.delta",
                            "item_id": "msg-test",
                            "output_index": 0,
                            "content_index": 0,
                            "delta": ANSWER,
                            "sequence_number": 3,
                            "logprobs": [],
                        },
                    ),
                    (
                        "response.output_text.done",
                        {
                            "type": "response.output_text.done",
                            "item_id": "msg-test",
                            "output_index": 0,
                            "content_index": 0,
                            "text": ANSWER,
                            "sequence_number": 4,
                            "logprobs": [],
                        },
                    ),
                    (
                        "response.content_part.done",
                        {
                            "type": "response.content_part.done",
                            "item_id": "msg-test",
                            "output_index": 0,
                            "content_index": 0,
                            "part": {"type": "output_text", "text": ANSWER},
                            "sequence_number": 5,
                        },
                    ),
                    (
                        "response.output_item.done",
                        {
                            "type": "response.output_item.done",
                            "output_index": 0,
                            "item": {
                                "id": "msg-test",
                                "type": "message",
                                "role": "assistant",
                                "status": "completed",
                                "content": [{"type": "output_text", "text": ANSWER}],
                            },
                            "sequence_number": 6,
                        },
                    ),
                    (
                        "response.completed",
                        {
                            "type": "response.completed",
                            "response": {
                                **response,
                                "status": "completed",
                                "output": [
                                    {
                                        "id": "msg-test",
                                        "type": "message",
                                        "role": "assistant",
                                        "status": "completed",
                                        "content": [
                                            {"type": "output_text", "text": ANSWER}
                                        ],
                                    }
                                ],
                                "usage": {
                                    "input_tokens": 100,
                                    "output_tokens": 2,
                                    "total_tokens": 102,
                                },
                            },
                            "sequence_number": 7,
                        },
                    ),
                ]
                for event, payload in events:
                    self.wfile.write(
                        f"event: {event}\ndata: {json.dumps(payload)}\n\n".encode()
                    )
                self.wfile.write(b"data: [DONE]\n\n")

        executable = os.environ.get("OPENCODE_V2_BIN") or shutil.which("opencode")
        assert executable is not None, "Set OPENCODE_V2_BIN to the installed V2 binary"
        executable = str(Path(executable).resolve(strict=True))
        just = shutil.which("just")
        assert just is not None, "Install just before running the native fixture"
        password = secrets.token_urlsafe(24)
        with tempfile.TemporaryDirectory(prefix="opencode-fallback-") as temporary:
            root = Path(temporary)
            home, project = root / "home", root / "project"
            fixture_repo = root / "repo"
            fixture_source = fixture_repo / "opencode/configs/rate-limit-fallback.json"
            fixture_source.parent.mkdir(parents=True)
            shutil.copy(source, fixture_source)
            shutil.copy(REPO / "justfile", fixture_repo / "justfile")
            home.mkdir()
            project.mkdir()
            env = {
                "HOME": str(home),
                "PATH": os.environ["PATH"],
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "OPENCODE_SERVER_PASSWORD": password,
                "OPENCODE_DISABLE_AUTOUPDATE": "true",
                "OPENCODE_DISABLE_MODELS_FETCH": "true",
                "OPENCODE_DISABLE_TELEMETRY": "true",
                "REPO": str(fixture_repo),
            }
            subprocess.run(
                [just, "install-rate-limit-fallback"],
                cwd=fixture_repo,
                env=env,
                check=True,
                timeout=30,
            )
            config_dir = home / ".config/opencode"
            self.assertEqual(config_dir.resolve(), fixture_repo / "opencode")
            self.assertEqual(
                (config_dir / "opencode-fallback.json").resolve(), fixture_source
            )
            compiled = json.loads(
                (OPENCODE / "configs/config_skeleton.json").read_text()
            )
            plugin = next(
                entry
                for entry in compiled["plugin"]
                if entry.endswith("/opencode-runtime-fallback")
            )
            plugin_path = fixture_repo / "opencode" / plugin
            package = json.loads((plugin_path / "package.json").read_text())
            self.assertEqual(package["version"], "0.3.1")
            with ThreadingHTTPServer(("127.0.0.1", 0), Provider) as provider:
                threading.Thread(target=provider.serve_forever, daemon=True).start()
                try:
                    providers = {}
                    for pair in first:
                        provider_id, model_id = pair.split("/", 1)
                        providers.setdefault(
                            provider_id,
                            {
                                "npm": "@ai-sdk/openai-compatible",
                                "name": provider_id,
                                "options": {
                                    "baseURL": f"http://127.0.0.1:{provider.server_port}/{provider_id}/v1",
                                    "apiKey": password,
                                },
                                "models": {},
                            },
                        )["models"][model_id] = {
                            "name": model_id,
                            "limit": {"context": 1048576, "output": 8192},
                        }
                    config = {
                        "model": first[0],
                        "compaction": {"auto": False},
                        "enabled_providers": list(providers),
                        "provider": providers,
                        "plugin": [plugin_path.as_uri()],
                    }
                    (config_dir / "opencode.json").write_text(json.dumps(config))
                    self._run_session(executable, project, env, first, calls, root)
                finally:
                    provider.shutdown()

    def _run_session(self, executable, project, env, first, calls, root) -> None:
        with socket.socket() as reservation:
            reservation.bind(("127.0.0.1", 0))
            port = reservation.getsockname()[1]
        auth = base64.b64encode(
            f"opencode:{env['OPENCODE_SERVER_PASSWORD']}".encode()
        ).decode()
        opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))

        def api(path, payload=None):
            request = urllib.request.Request(
                f"http://127.0.0.1:{port}/api{path}",
                data=json.dumps(payload).encode() if payload is not None else None,
                headers={
                    "Authorization": f"Basic {auth}",
                    "Content-Type": "application/json",
                },
            )
            with opener.open(request, timeout=10) as response:
                body = response.read()
                return json.loads(body) if body else None

        with (
            (root / "server.log").open("w+") as log,
            subprocess.Popen(
                [executable, "serve", "--hostname", "127.0.0.1", "--port", str(port)],
                cwd=project,
                env=env,
                stdout=log,
                stderr=subprocess.STDOUT,
            ) as host,
        ):
            try:
                deadline = time.monotonic() + 15
                while True:
                    try:
                        info = api("/info")
                        break
                    except (urllib.error.URLError, ConnectionError):
                        if host.poll() is not None or time.monotonic() >= deadline:
                            raise
                        time.sleep(0.1)
                assert isinstance(info, dict)
                self.assertTrue(info["version"].startswith("2."))
                created = api(
                    "/session",
                    {
                        "title": "Fallback regression",
                        "location": {"directory": str(project)},
                    },
                )
                assert isinstance(created, dict)
                session = created.get("data", created)["id"]
                api(
                    f"/session/{session}/prompt",
                    {"text": "Reply with exactly the fixture answer."},
                )
                deadline = time.monotonic() + 15
                while True:
                    body = api(f"/session/{session}/message")
                    assert isinstance(body, (dict, list))
                    transcript = (
                        body.get("data", body.get("messages", body))
                        if isinstance(body, dict)
                        else body
                    )
                    assistants = [
                        message
                        for message in transcript
                        if message.get("type") == "assistant"
                    ]
                    if (
                        transcript
                        and transcript[0].get("type") == "idle"
                        and transcript[0].get("outcome") == "succeeded"
                        and assistants
                        and assistants[0].get("finish") == "stop"
                        and ANSWER in json.dumps(assistants[0].get("content"))
                    ):
                        break
                    self.assertLess(
                        time.monotonic(),
                        deadline,
                        f"Fallback did not complete: {calls}; transcript={json.dumps(body)[-12000:]}",
                    )
                    time.sleep(0.1)
                self.assertEqual(calls, first)
                model = assistants[0]["model"]
                self.assertEqual(f"{model['providerID']}/{model['id']}", first[-1])
                self.assertEqual(
                    [message["error"]["status"] for message in assistants[1:]],
                    [429, 402],
                )
                result = api("/session")
                assert isinstance(result, dict)
                sessions = result["data"]
                self.assertEqual(
                    next(s for s in sessions if s["id"] == session)["outcome"],
                    "succeeded",
                )
                print("Recovered session on", " -> ".join(calls))
            finally:
                host.terminate()
                try:
                    host.wait(timeout=10)
                except subprocess.TimeoutExpired:
                    host.kill()
                    host.wait()


if __name__ == "__main__":
    unittest.main()
