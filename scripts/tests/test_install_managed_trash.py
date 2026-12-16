"""Exercise install-managed-trash against a stub uv in a disposable home."""

import os
import subprocess
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "install-managed-trash"

STUB_UV = """#!/usr/bin/env bash
set -euo pipefail
printf '%s\\n' "$*" >> "$HOME/uv.log"
for name in trash trash-empty; do
    printf '#!/usr/bin/env bash\\nprintf "%%s\\\\n" %s\\n' "$STUB_VERSION" > "$UV_TOOL_BIN_DIR/$name"
    chmod +x "$UV_TOOL_BIN_DIR/$name"
done
"""


class InstallManagedTrashTest(unittest.TestCase):
    def setUp(self):
        self.home = Path(tempfile.mkdtemp())
        self.bin = self.home / ".local/bin"
        self.bin.mkdir(parents=True)
        tools = self.home / "tools"
        tools.mkdir()
        uv = tools / "uv"
        uv.write_text(STUB_UV)
        uv.chmod(0o755)
        self.env = {
            "HOME": str(self.home),
            "PATH": f"{tools}:/usr/bin:/bin",
            "STUB_VERSION": "0.23.11.10",
        }

    def run_script(self, ok=True):
        result = subprocess.run(
            [str(SCRIPT)], env=self.env, capture_output=True, text=True, check=False
        )
        if ok:
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
        return result

    def uv_calls(self):
        log = self.home / "uv.log"
        return log.read_text().splitlines() if log.exists() else []

    def test_installs_the_pinned_launcher_once_and_names_it(self):
        line = f"uid={os.getuid()} managed-trash={self.bin}/trash version=0.23.11.10\n"
        self.assertEqual(self.run_script().stdout, line)
        self.assertEqual(
            self.uv_calls(), ["tool install --force trash-cli==0.23.11.10"]
        )
        self.assertEqual(self.run_script().stdout, line)
        self.assertEqual(len(self.uv_calls()), 1)

    def test_replaces_a_launcher_of_another_version(self):
        old = self.bin / "trash"
        old.write_text('#!/usr/bin/env bash\nprintf "%s\\n" 0.22.0\n')
        old.chmod(0o755)
        self.run_script()
        self.assertEqual(
            self.uv_calls(), ["tool install --force trash-cli==0.23.11.10"]
        )

    def test_fails_when_the_install_does_not_give_the_pinned_version(self):
        self.env["STUB_VERSION"] = "0.24.0"
        result = self.run_script(ok=False)
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn("managed-trash=", result.stdout)
        self.assertEqual(
            self.uv_calls(), ["tool install --force trash-cli==0.23.11.10"]
        )


if __name__ == "__main__":
    unittest.main()
