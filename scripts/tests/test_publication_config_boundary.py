import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest


ROOT = Path(__file__).resolve().parents[2]


class PublicationConfigBoundaryTest(unittest.TestCase):
    def test_push_validates_candidate_without_writing_foreign_config(self):
        with tempfile.TemporaryDirectory(prefix="publication-config-") as temp:
            top = Path(temp)
            home = top / "home"
            primary = home / "ai"
            candidate = top / "candidate"
            for checkout in (primary, candidate):
                config = checkout / "opencode"
                shutil.copytree(ROOT / "opencode/configs", config / "configs")
                (config / "scripts").mkdir()
                shutil.copy2(ROOT / "opencode/scripts/build_config.py", config / "scripts")
                for name in ("pyproject.toml", "uv.lock"):
                    shutil.copy2(ROOT / "opencode" / name, config / name)
                shutil.copy2(ROOT / "justfile", checkout / "justfile")
            (home / ".config").mkdir()
            (home / ".config/opencode").symlink_to(primary / "opencode")
            environment = Path(sys.executable).parent.parent
            (primary / "opencode/.venv").symlink_to(environment)
            foreign = primary / "opencode/opencode.json"
            foreign.write_bytes(b'{"foreign_dirty_config":true}\n')
            before = foreign.read_bytes(), foreign.stat().st_mtime_ns, foreign.stat().st_ino
            env = {**os.environ, "HOME": str(home), "REPO": str(primary),
                   "UV_PROJECT_ENVIRONMENT": str(environment), "UV_NO_SYNC": "1",
                   "UV_OFFLINE": "1", "PYTHONDONTWRITEBYTECODE": "1",
                   "AI_REVIEW_CI_PRE_PUSH_REMOTE": "origin"}
            new = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=ROOT, text=True).strip()
            old = subprocess.check_output(["git", "rev-parse", "HEAD^"], cwd=ROOT, text=True).strip()
            refs = f"refs/heads/main {new} refs/heads/main {old}\n"

            def validate():
                result = subprocess.run(["just", "--justfile", str(candidate / "justfile"),
                                         "--working-directory", str(ROOT), "test-push"],
                                        input=refs, cwd=ROOT, env=env, text=True,
                                        capture_output=True, timeout=50)
                print(result.stdout + result.stderr, flush=True)
                return result

            result = validate()
            self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
            self.assertIn("Push syntax:", result.stdout + result.stderr)
            self.assertEqual((foreign.read_bytes(), foreign.stat().st_mtime_ns,
                              foreign.stat().st_ino), before)
            self.assertFalse((candidate / "opencode/opencode.json").exists())
            (candidate / "opencode/configs/config_skeleton.json").write_text("invalid JSON")
            result = validate()
            self.assertNotEqual(result.returncode, 0)
            self.assertIn("JSONDecodeError", result.stdout + result.stderr)
            self.assertEqual((foreign.read_bytes(), foreign.stat().st_mtime_ns,
                              foreign.stat().st_ino), before)


if __name__ == "__main__":
    unittest.main()
