import os
import sqlite3
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parents[3]
PLUGIN = Path.home() / ".local/share/tmux/plugins/tmux-restore"


class OpenCodeRestoreTest(unittest.TestCase):
    def test_pinned_session_wins_and_unpinned_or_archived_sessions_do_not_launch(self):
        with tempfile.TemporaryDirectory(prefix="tmux-opencode-restore-") as tmp:
            root = Path(tmp)
            proc = root / "proc"
            process = proc / "101"
            directory = root / "project"
            data = root / "data"
            config = root / "config"
            for path in (process / "task/101", directory, data / "opencode", config / "tmux-restore"):
                path.mkdir(parents=True)
            (config / "tmux-restore/agents").symlink_to(REPO / "dotfiles/tmux-restore/agents")
            (proc / "stat").write_text("btime 1700000000\n")
            (process / "comm").write_text("opencode\n")
            (process / "stat").write_text("101 (opencode) S 1 0 0 0 -1 0 0 0 0 0 0 0 0 0 20 0 1 0 5000 0 0\n")
            (process / "cwd").symlink_to(directory)
            (process / "task/101/children").write_text("")
            (process / "environ").write_bytes(f"XDG_DATA_HOME={data}\0".encode())
            with sqlite3.connect(data / "opencode/opencode.db") as db:
                db.execute("create table session_v2 (id text primary key, parent_id text, directory text, time_updated integer, time_archived integer)")
                db.executemany("insert into session_v2 values (?, null, ?, ?, ?)", [
                    ("ses_owner", str(directory), 1700000100000, None),
                    ("ses_competing", str(directory), 1700000200000, None),
                    ("ses_archived", str(directory), 1700000300000, 1700000300000),
                ])
            env = dict(os.environ, TMUX_RESTORE_PROC=str(proc), XDG_CONFIG_HOME=str(config))
            expected_shell = "TMUX_RESTORE=1 printf '%s\\n' 'OpenCode: no recoverable pinned session ID; use the native session list.'"
            for args, expected in [
                (["--session", "ses_owner", "--model", "owner/model"], "TMUX_RESTORE=1 opencode -s ses_owner --model owner/model"),
                ([], expected_shell),
                (["--session", "ses_archived"], expected_shell),
                (["--session", "ses_missing"], expected_shell),
            ]:
                with self.subTest(args=args):
                    (process / "cmdline").write_bytes(b"\0".join(x.encode() for x in ["opencode", *args]) + b"\0")
                    result = subprocess.run(
                        ["bash", "-c", 'source "$1"; load_agents; ZSH=1; rewrite 101 "opencode"; printf "%s" "$NEW"', "test", str(PLUGIN / "scripts/save-hook.sh")],
                        env=env, capture_output=True, text=True, timeout=5,
                    )
                    self.assertEqual(result.returncode, 0, result.stderr)
                    self.assertEqual(result.stdout, expected)


if __name__ == "__main__":
    unittest.main()
