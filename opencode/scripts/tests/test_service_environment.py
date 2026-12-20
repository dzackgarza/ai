"""Check the native shared-service child at exec, before any provider request."""

import json
import os
import secrets
import shutil
import socket
import subprocess
import tempfile
import unittest
from pathlib import Path


class ServiceEnvironmentTest(unittest.TestCase):
    def test_authorization_and_rotation_at_spawn(self) -> None:
        executable = os.environ.get("OPENCODE_V2_BIN") or shutil.which("opencode")
        self.assertIsNotNone(executable)
        binary = Path(executable).resolve(strict=True)
        with tempfile.TemporaryDirectory(prefix="opencode-spawn-") as directory:
            home = Path(directory)
            config = home / ".config/opencode"
            config.mkdir(parents=True)
            settings = config / "service.json"
            with socket.socket() as reservation:
                reservation.bind(("127.0.0.1", 0))
                port = reservation.getsockname()[1]
            settings.write_text(json.dumps({"port": port, "env": {"OPENCODE_TEST_KEEP": "fixture"}}))
            settings.chmod(0o600)
            env = {
                "HOME": directory,
                "XDG_CONFIG_HOME": str(home / ".config"),
                "XDG_DATA_HOME": str(home / ".local/share"),
                "XDG_STATE_HOME": str(home / ".local/state"),
                "XDG_CACHE_HOME": str(home / ".cache"),
                "PATH": os.environ["PATH"],
                "OPENCODE_DISABLE_AUTOUPDATE": "true",
                "OPENCODE_DISABLE_MODELS_FETCH": "true",
                "OPENCODE_DISABLE_TELEMETRY": "true",
            }
            rc = home / ".envrc"
            registration = home / ".local/state/opencode/service.json"
            name = "OPENMATH_OS_API_KEY"
            first, second, stale = [secrets.token_urlsafe(32) for _ in range(3)]

            def check_child(expected: str | None) -> None:
                def invoke(*args: str) -> bytes:
                    return subprocess.run(
                        [binary, *args], cwd=home, env=env, check=True,
                        capture_output=True, timeout=25,
                    ).stdout

                try:
                    invoke("api", "GET", "/api/session/active")
                    pid = json.loads(registration.read_text())["pid"]
                    proc = Path("/proc") / str(pid)
                    self.assertEqual((proc / "exe").resolve(), binary)
                    initial = (proc / "environ").read_bytes().split(b"\0")
                    values = [v for v in initial if v.startswith(f"{name}=".encode())]
                    wanted = [] if expected is None else [f"{name}={expected}".encode()]
                    self.assertTrue(values == wanted, "incorrect service credential at exec")
                    self.assertTrue(b"OPENCODE_TEST_KEEP=fixture" in initial)
                    self.assertFalse(any(v.startswith(b"UNRELATED_FROM_HOME=") for v in initial))
                    public = invoke("api", "GET", "/api/provider")
                    self.assertFalse(any(token.encode() in public for token in (first, second, stale)))
                finally:
                    invoke("service", "stop")

            def authorize(value: str) -> None:
                rc.write_text(f"export {name}={value}\nexport UNRELATED_FROM_HOME=yes\n")
                subprocess.run(
                    ["direnv", "allow", directory], env=env, cwd=home,
                    capture_output=True, check=True, timeout=5,
                )

            check_child(None)
            authorize(first)
            check_child(first)
            env[name] = stale
            rc.write_text("exit 1\n")
            check_child(None)
            authorize(second)
            check_child(second)
            for path in home.rglob("*"):
                if path != rc and path.is_file():
                    data = path.read_bytes()
                    self.assertFalse(any(token.encode() in data for token in (first, second, stale)),
                                     f"credential persisted in {path.relative_to(home)}")


if __name__ == "__main__":
    unittest.main()
