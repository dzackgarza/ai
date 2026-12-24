import contextlib
import importlib.util
import io
import json
import tempfile
import unittest
from pathlib import Path

import tomlkit

SYNC_PATH = Path(__file__).resolve().parents[2] / "mcp" / "sync_mcp_configs.py"
spec = importlib.util.spec_from_file_location("sync_mcp_configs", SYNC_PATH)
sync = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sync)


def manifest(project: Path, missing: Path) -> dict:
    return {
        "common": {
            "everywhere": {"command": "uvx", "args": ["tool"]},
            "editor": {"command": "uvx", "args": ["editor"], "projects": [str(project)]},
            "absent": {"command": "uvx", "args": ["absent"], "projects": [str(missing)]},
        },
        "harnesses": {
            "claude": {"enabled": True},
            "opencode": {"enabled": True},
            "codex": {"enabled": True},
            "amp": {"enabled": True},
        },
    }


class SyncMcpProjectsTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.tmp_path = Path(directory.name)

    def test_user_level_omits_project_definitions_for_harnesses_with_project_files(self):
        config = manifest(self.tmp_path, self.tmp_path / "gone")
        for name in ("claude", "opencode", "codex"):
            built = sync.build_mcp_config_for_harness(config, name, sync.HARNESS_FORMATS[name])
            assert list(built) == ["everywhere"]

    def test_user_level_keeps_project_definition_for_other_harness_only_when_directory_exists(self):
        config = manifest(self.tmp_path, self.tmp_path / "gone")
        built = sync.build_mcp_config_for_harness(config, "amp", sync.HARNESS_FORMATS["amp"])
        assert list(built) == ["everywhere", "editor"]

    def test_project_files_written_for_existing_directory_and_missing_one_skipped(self):
        project = self.tmp_path / "project"
        project.mkdir()
        missing = self.tmp_path / "gone"
        printed = io.StringIO()
        with contextlib.redirect_stdout(printed):
            sync.sync_projects(manifest(project, missing), dry_run=False, only=None)
        assert list(json.loads((project / ".mcp.json").read_text())["mcpServers"]) == ["editor"]
        assert list(json.loads((project / "opencode.json").read_text())["mcp"]) == ["editor"]
        codex = tomlkit.parse((project / ".codex" / "config.toml").read_text())
        assert list(codex["mcp_servers"]) == ["editor"]
        assert not missing.exists()
        assert f"Skipping project {missing}" in printed.getvalue()


if __name__ == "__main__":
    unittest.main()
