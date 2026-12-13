import json
import os
import secrets
import shutil
import socket
import subprocess
import tempfile
import threading
import unittest
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
MODEL = "moonshotai/kimi-k3.1-pro"
ANSWER = "credential delivery verified"


class OpenCodeServiceCredentialsTest(unittest.TestCase):
    def test_uncredentialed_client_auto_starts_credentialed_service(self) -> None:
        executable = os.environ.get("OPENCODE_V2_BIN") or shutil.which("opencode")
        assert executable is not None, "Set OPENCODE_V2_BIN to the installed OpenCode binary"
        executable = str(Path(executable).resolve(strict=True))
        fixture_token = secrets.token_urlsafe(32)
        calls: list[int] = []

        class Provider(BaseHTTPRequestHandler):
            def do_POST(self) -> None:
                request = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
                status = 200 if self.headers.get("Authorization") == f"Bearer {fixture_token}" else 401
                calls.append(status)
                self.send_response(status)
                if status == 401:
                    self.send_header("Content-Type", "application/json")
                    self.end_headers()
                    self.wfile.write(b'{"error":{"message":"Authorization required","type":"invalid_api_key"}}')
                    return
                self.send_header("Content-Type", "text/event-stream")
                self.end_headers()
                for delta, reason in [({"role": "assistant", "content": ANSWER}, None), ({}, "stop")]:
                    chunk = {
                        "id": "chatcmpl-test", "object": "chat.completion.chunk", "created": 1,
                        "model": request["model"],
                        "choices": [{"index": 0, "delta": delta, "finish_reason": reason}],
                    }
                    self.wfile.write(f"data: {json.dumps(chunk)}\n\n".encode())
                self.wfile.write(b"data: [DONE]\n\n")

        with tempfile.TemporaryDirectory(prefix="opencode-service-credentials-") as temporary:
            root = Path(temporary)
            home = root / "home"
            home.mkdir()
            project = root / "project"
            project.mkdir()
            repo = root / "repo"
            config = repo / "opencode"
            config.mkdir(parents=True)
            shutil.copy(REPO / "justfile", repo / "justfile")
            shutil.copytree(REPO / "opencode/scripts/maintenance", config / "scripts/maintenance")
            env = {
                "HOME": str(home), "PATH": os.environ["PATH"], "REPO": str(repo),
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "OPENCODE_DISABLE_AUTOUPDATE": "true", "OPENCODE_DISABLE_MODELS_FETCH": "true",
                "OPENCODE_DISABLE_TELEMETRY": "true",
            }
            with socket.socket() as reservation:
                reservation.bind(("127.0.0.1", 0))
                port = reservation.getsockname()[1]
            service_config = config / "service.json"
            service_config.write_text(json.dumps({"port": port, "env": {"OPENCODE_TEST_KEEP": "fixture"}}))
            service_config.chmod(0o600)
            (home / ".envrc").write_text(f"export OPENMATH_OS_API_KEY={fixture_token}\n")
            subprocess.run(["direnv", "allow", str(home)], env=env, check=True, timeout=5)
            subprocess.run(["just", "_link-opencode-home"], cwd=repo, env=env, check=True, timeout=10)
            with ThreadingHTTPServer(("127.0.0.1", 0), Provider) as provider:
                threading.Thread(target=provider.serve_forever, daemon=True).start()
                source = json.loads((REPO / "opencode/configs/providers/openmathos.json").read_text())
                source["options"]["baseURL"] = f"http://127.0.0.1:{provider.server_port}/v1"
                source["models"] = {MODEL: source["models"][MODEL]}
                source.pop("whitelist", None)
                source.pop("blacklist", None)
                (config / "opencode.json").write_text(json.dumps({
                    "provider": {"openmathos": source}, "enabled_providers": ["openmathos"],
                }))
                try:
                    result = subprocess.run(
                        [executable, "run", "--model", f"openmathos/{MODEL}", "--archived",
                         "--title", "Service credential regression", "Reply with the fixture answer."],
                        cwd=project, env=env, capture_output=True, text=True, timeout=35,
                    )
                    self.assertEqual(calls, [200], f"Provider authentication failed: {result.stderr}")
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertIn(ANSWER, result.stdout)
                    kept = subprocess.run([executable, "service", "get", "env", "OPENCODE_TEST_KEEP"],
                                          cwd=project, env=env, check=True, capture_output=True, text=True, timeout=5)
                    self.assertEqual(kept.stdout.strip(), "fixture")
                    self.assertEqual(service_config.stat().st_mode & 0o777, 0o600)
                finally:
                    subprocess.run([executable, "service", "stop"], cwd=project, env=env, check=True, timeout=10)
                    provider.shutdown()


if __name__ == "__main__":
    unittest.main()
