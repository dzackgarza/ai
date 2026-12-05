from __future__ import annotations

import json
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
HOOK = REPO / "hooks" / "just-privacy.py"
PLUGIN = REPO / "hooks" / "opencode-just-privacy" / "index.js"


def run_hook(command: str | list[str], cwd: Path, workdir: str | None = None) -> dict[str, object] | None:
    tool_input: dict[str, object] = {"command": command}
    if workdir is not None:
        tool_input["workdir"] = workdir
    payload = {"cwd": str(cwd), "tool_input": tool_input}
    result = subprocess.run(
        ["uv", "run", "--locked", "--script", str(HOOK)],
        input=json.dumps(payload),
        capture_output=True,
        text=True,
        check=True,
    )
    out = result.stdout.strip()
    return json.loads(out) if out else None


class JustPrivacyHookTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.repo = Path(self.tmp.name) / "proj"
        self.repo.mkdir()
        (self.repo / ".git").mkdir()
        (self.repo / "justfile").write_text(
            "test-file file case='':\n    @echo {{file}} {{case}}\n\n"
            "[private]\ntest-ci:\n    @echo ci\n\n"
            "[private]\nbuild:\n    @echo build\n"
        )
        self.no_just = Path(self.tmp.name) / "plain"
        self.no_just.mkdir()
        (self.no_just / ".git").mkdir()

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def assert_denied(self, command: str | list[str], cwd: Path | None = None) -> str:
        res = run_hook(command, cwd or self.repo)
        self.assertIsNotNone(res, f"Expected denial for {command!r}")
        out = res["hookSpecificOutput"]
        self.assertEqual(out["permissionDecision"], "deny")
        return str(out["permissionDecisionReason"])

    def assert_allowed(self, command: str | list[str], cwd: Path | None = None) -> None:
        res = run_hook(command, cwd or self.repo)
        self.assertIsNone(res, f"Expected allow for {command!r}, got {res}")

    def test_private_and_public_just_recipes(self) -> None:
        self.assertIn("Private Just recipe", self.assert_denied("just test-ci"))
        self.assertIn("Private Just recipe", self.assert_denied("just build"))
        self.assert_allowed("just test-file tests/a.test.ts")
        self.assert_allowed("just --list")

    def test_manual_build_and_test_commands_blocked_in_just_repo(self) -> None:
        blocked = [
            "cargo build --locked --manifest-path src-tauri/Cargo.toml",
            "cargo test git_info::tests::foo -- --exact",
            "cargo clippy --all-targets",
            "bun run cos:build",
            "bun run typecheck",
            "bun test tests/a.test.ts",
            "node --import tsx --test scripts/test-a.ts",
            "pytest tests/test_a.py",
            "python3 -m pytest -q",
            "uv run --with pytest pytest -q",
            "ruff check .",
            "bash -c 'cargo test'",
            "set -o pipefail; cargo test --locked foo",
        ]
        for cmd in blocked:
            reason = self.assert_denied(cmd)
            self.assertIn("Manual build/test command", reason)

    def test_non_build_and_non_just_repo_commands_allowed(self) -> None:
        allowed = [
            "git status",
            "git commit -m 'msg'",
            "cargo --version",
            "rustc --version",
            "bun --no-install scripts/helper.ts",
            "bun run dev",
            "python3 scripts/helper.py",
            "pytest --version",
        ]
        for cmd in allowed:
            self.assert_allowed(cmd)
        self.assert_allowed("cargo test", cwd=self.no_just)

    def test_opencode_v2_plugin_enforces_same_policy(self) -> None:
        script = (
            f"import plugin from {json.dumps(PLUGIN.as_uri())};\n"
            "let hook;\n"
            f"await plugin.setup({{ location: {{ directory: {json.dumps(str(self.repo))} }}, "
            "tool: { hook: async (name, cb) => { if (name === 'execute.before') hook = cb; } } });\n"
            "await hook({ tool: 'bash', input: { command: 'just test-file a.test.ts' } });\n"
            "let denied = '';\n"
            "try { await hook({ tool: 'bash', input: { command: 'cargo build' } }); } catch (e) { denied = e.message; }\n"
            "if (!denied.includes('Manual build/test command')) throw new Error('expected cargo build denial, got: ' + denied);\n"
            "let ptyDenied = '';\n"
            "try { await hook({ tool: 'pty_spawn', input: { command: 'just', args: ['test-ci'] } }); } catch (e) { ptyDenied = e.message; }\n"
            "if (!ptyDenied.includes('Private Just recipe')) throw new Error('expected pty denial, got: ' + ptyDenied);\n"
            "console.log('PLUGIN_OK');\n"
        )
        result = subprocess.run(["bun", "-e", script], capture_output=True, text=True, check=True)
        self.assertIn("PLUGIN_OK", result.stdout)


if __name__ == "__main__":
    unittest.main()
