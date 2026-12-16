import json
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import unittest
from contextlib import closing
from pathlib import Path

OPENCODE = Path(__file__).resolve().parents[2]
CONFIGS = OPENCODE / "configs"


class RateLimitFallbackTest(unittest.TestCase):
    def test_chain_contains_all_whitelisted_models_in_score_order(self) -> None:
        whitelisted = set()
        for fragment in (CONFIGS / "providers").glob("*.json"):
            provider = json.loads(fragment.read_text())
            allowed = set(provider.get("whitelist") or provider.get("models", {}))
            allowed.difference_update(provider.get("blacklist") or [])
            whitelisted.update(f"{fragment.stem}/{model}" for model in allowed)
        scores = {}
        score_table = (
            (CONFIGS / "providers/notes/model-scores.md")
            .read_text()
            .split("## Scores\n", 1)[1]
        )
        for row in score_table.splitlines():
            cells = row.split("|")
            if len(cells) > 4 and cells[1].strip().isdigit():
                for model in re.findall(r"`([^`]+)`", cells[3]):
                    scores[model] = (int(cells[1]), cells[2].strip())

        for fragment in (CONFIGS / "providers").glob("*.json"):
            provider = json.loads(fragment.read_text())
            for model in provider.get("whitelist") or provider.get("models", {}):
                qualified = f"{fragment.stem}/{model}"
                if qualified in whitelisted:
                    score, name = scores[qualified]
                    self.assertEqual(
                        provider["models"][model]["name"], f"[{score}] {name}"
                    )

        config = json.loads((CONFIGS / "rate-limit-fallback.json").read_text())
        chain = config["fallback_models"]
        expected_chain = [
            "nvidia/moonshotai/kimi-k3.1-pro",
            "openmathos/moonshotai/kimi-k3.1-pro",
            "opencode/muse-ember-1.1-free",
            "opencode/deepseek-v4.1-flash-free",
            "openmathos/deepseek/deepseek-v4.1-flash",
            "tokenharbor/deepseek-v4.1-flash:free",
            "openmathos/thinkingmachines/inkling-2-small",
            "nvidia/thinkingmachines/inkling-2-small",
            "nvidia/minimaxai/minimax-m3.1-flash",
            "nvidia/stepfun-ai/step-5-preview",
            "opencode/hy4-flash-free",
            "nvidia/z-ai/glm-5.3-flash",
            "openmathos/z-ai/glm-5.3-flash",
            "opencode/mimo-v2.6-flash-free",
            "tokenharbor/mimo-v2.6-flash:free",
            "opencode/big-pickle",
            "kilo/stealth/glyph-cluster",
            "opencode/iceman-free",
            "opencode/seaglass-alpha-free",
            "openmathos/meta/muse-spark-open",
            "openmathos/z-ai/glm-5.3",
            "nvidia/mistralai/mistral-large-4-1t-a52b",
            "openmathos/mistralai/mistral-large-4-0",
            "kilo/reflection/beam-contributor",
            "tokenharbor/mimo-v2.5:free",
            "openrouter/openrouter/free",
        ]
        self.assertTrue(config["enabled"])
        self.assertGreaterEqual(config["max_fallback_attempts"], len(chain) - 1)
        self.assertEqual(len(chain), len(set(chain)))
        self.assertEqual(chain, expected_chain)
        self.assertEqual(set(chain), whitelisted)
        self.assertTrue(whitelisted <= scores.keys())
        self.assertEqual(scores["openrouter/openrouter/free"][0], 11)
        ranked = [scores[model][0] for model in chain]
        self.assertEqual(ranked, sorted(ranked, reverse=True))

    def test_upper_anchor_interval_uses_quadratic_mapping(self) -> None:
        normalized = (40.76 - 32.40) / (63.48 - 32.40)
        expected = round(50 + 50 * normalized**2)
        provider, model = "opencode", "muse-ember-1.1-free"
        config = json.loads((CONFIGS / "providers" / f"{provider}.json").read_text())
        self.assertEqual(
            config["models"][model]["name"], f"[{expected}] Muse Ember 1.1"
        )


class OpenCodeInstallLayoutTest(unittest.TestCase):
    def install_fixture(self, root: Path) -> tuple[Path, Path, dict[str, str]]:
        home = root / "home"
        repo = home / "Dropbox/repos/ai"
        bin_dir = root / "bin"
        repo.mkdir(parents=True)
        bin_dir.mkdir()
        (home / "ai").symlink_to(repo, target_is_directory=True)
        shutil.copy(OPENCODE.parent / "justfile", repo / "justfile")
        for relative in (
            "AGENTS.global.md",
            "dotfiles/tmux.conf",
            "dotfiles/tmux-powerline/config.sh",
            "dotfiles/tmux-powerline/themes/my-theme.sh",
            "opencode/configs/rate-limit-fallback.json",
            "opencode/agents/interactive.md",
            "opencode/scripts/skill/config.toml",
            "scripts/install-delivered-source",
        ):
            destination = repo / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(OPENCODE.parent / relative, destination)
        (repo / "opencode/skills").mkdir()
        for command in ("bun", "uv"):
            executable = bin_dir / command
            executable.write_text("#!/bin/sh\nexit 0\n")
            executable.chmod(0o755)
        systemctl = bin_dir / "systemctl"
        systemctl.write_text("#!/bin/sh\nexit 1\n")
        systemctl.chmod(0o755)
        subprocess.run(["git", "init", "-q"], cwd=repo, check=True, timeout=15)
        (repo / ".git/info/exclude").write_text("*\n")
        return (
            home,
            repo,
            {
                "HOME": str(home),
                "REPO": str(home / "ai"),
                "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
                "GIT_CONFIG_GLOBAL": os.devnull,
                "GIT_CONFIG_SYSTEM": os.devnull,
            },
        )

    def test_plugin_install_then_full_install_preserves_existing_config(self) -> None:
        for existing in (False, True):
            with (
                self.subTest(existing=existing),
                tempfile.TemporaryDirectory(dir="/dev/shm") as temporary,
            ):
                home, repo, env = self.install_fixture(Path(temporary))
                config = home / ".config/opencode"
                if existing:
                    config.mkdir(parents=True)
                    (config / "custom.json").write_text("user configuration")
                for recipe in ("install-plugins", "install", "install-plugins"):
                    result = subprocess.run(
                        ["just", recipe],
                        cwd=home / "ai",
                        env=env,
                        capture_output=True,
                        text=True,
                        timeout=15,
                    )
                    self.assertEqual(
                        result.returncode, 0, result.stdout + result.stderr
                    )
                self.assertTrue(config.is_symlink())
                self.assertEqual(config.resolve(), repo / "opencode")
                self.assertEqual(
                    (config / "opencode-fallback.json").resolve(),
                    repo / "opencode/configs/rate-limit-fallback.json",
                )
                backups = list(config.parent.glob("opencode.bak.*"))
                self.assertEqual(len(backups), int(existing))
                if existing:
                    self.assertEqual(
                        (backups[0] / "opencode/custom.json").read_text(),
                        "user configuration",
                    )

    def test_ensemble_state_moves_to_local_state(self) -> None:
        with tempfile.TemporaryDirectory(dir="/dev/shm") as temporary:
            home, repo, env = self.install_fixture(Path(temporary))
            config = home / ".config/opencode"
            config.parent.mkdir(parents=True)
            config.symlink_to(repo / "opencode", target_is_directory=True)
            self.assertTrue(config.is_symlink())
            self.assertEqual(config.resolve(), repo / "opencode")
            session_id = f"ses-native-{Path(temporary).name}"
            payload = f"preserved-native-state-{Path(temporary).name}"
            with closing(sqlite3.connect(config / "ensemble.db")) as source:
                self.assertEqual(
                    (config / "ensemble.db").resolve(),
                    repo / "opencode/ensemble.db",
                )
                self.assertFalse((config / "ensemble.db").is_symlink())
                self.assertEqual(
                    source.execute("PRAGMA journal_mode=WAL").fetchone()[0], "wal"
                )
                source.execute(
                    "CREATE TABLE session_state "
                    "(session_id TEXT PRIMARY KEY, payload TEXT NOT NULL)"
                )
                source.execute(
                    "INSERT INTO session_state(session_id, payload) VALUES (?, ?)",
                    (session_id, payload),
                )
                source.commit()
                original_reference = Path(temporary) / "original-state"
                original_reference.mkdir()
                with closing(
                    sqlite3.connect(original_reference / "ensemble.db")
                ) as copied:
                    source.backup(copied)
                    copied.commit()
                original_bytes = (original_reference / "ensemble.db").read_bytes()
                result = subprocess.run(
                    ["just", "install"],
                    cwd=home / "ai",
                    env=env,
                    capture_output=True,
                    text=True,
                    timeout=30,
                )
                self.assertEqual(result.returncode, 0, result.stdout + result.stderr)
                local_state = home / ".local/state/opencode"
                for name in ("ensemble.db", "ensemble.db-wal", "ensemble.db-shm"):
                    installed = config / name
                    self.assertTrue(installed.is_symlink())
                    self.assertEqual(installed.resolve(), local_state / name)
                self.assertEqual(config.resolve(), repo / "opencode")
                self.assertEqual(
                    (config / "opencode-fallback.json").resolve(),
                    repo / "opencode/configs/rate-limit-fallback.json",
                )
                reopened = subprocess.run(
                    [
                        sys.executable,
                        "-c",
                        "import json, sqlite3, sys\n"
                        "db = sqlite3.connect(sys.argv[1])\n"
                        "print(json.dumps({\n"
                        "    'quick_check': db.execute('PRAGMA quick_check').fetchone()[0],\n"
                        "    'payload': db.execute(\n"
                        "        'SELECT payload FROM session_state WHERE session_id = ?',\n"
                        "        (sys.argv[2],),\n"
                        "    ).fetchone()[0],\n"
                        "}))\n",
                        str(local_state / "ensemble.db"),
                        session_id,
                    ],
                    check=True,
                    capture_output=True,
                    text=True,
                    timeout=15,
                )
                self.assertEqual(
                    json.loads(reopened.stdout),
                    {"quick_check": "ok", "payload": payload},
                )
                self.assertEqual(list(config.parent.glob("opencode.bak.*")), [])
                self.assertEqual(
                    (original_reference / "ensemble.db").read_bytes(), original_bytes
                )
                original = sqlite3.connect(original_reference / "ensemble.db")
                with closing(original):
                    self.assertEqual(
                        original.execute("PRAGMA quick_check").fetchone()[0], "ok"
                    )
                    self.assertEqual(
                        original.execute(
                            "SELECT payload FROM session_state WHERE session_id = ?",
                            (session_id,),
                        ).fetchone()[0],
                        payload,
                    )


if __name__ == "__main__":
    unittest.main()
