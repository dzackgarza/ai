import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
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
        self.assertTrue(config["enabled"])
        self.assertGreaterEqual(config["max_fallback_attempts"], len(chain) - 1)
        self.assertEqual(len(chain), len(set(chain)))
        self.assertEqual(set(chain), whitelisted)
        self.assertTrue(whitelisted <= scores.keys())
        ranked = [scores[model][0] for model in chain]
        self.assertEqual(ranked, sorted(ranked, reverse=True))

    def test_upper_anchor_interval_uses_quadratic_mapping(self) -> None:
        normalized = (40.76 - 32.40) / (63.48 - 32.40)
        expected = round(50 + 50 * normalized**2)
        for provider, model in (
            ("opencode", "muse-ember-1.1-free"),
            ("openrouter", "meta/muse-ember-1.1:free"),
        ):
            config = json.loads(
                (CONFIGS / "providers" / f"{provider}.json").read_text()
            )
            self.assertEqual(
                config["models"][model]["name"], f"[{expected}] Muse Ember 1.1"
            )


class OpenCodeInstallLayoutTest(unittest.TestCase):
    def test_plugin_install_then_full_install_preserves_existing_config(self) -> None:
        for existing in (False, True):
            with (
                self.subTest(existing=existing),
                tempfile.TemporaryDirectory() as temporary,
            ):
                root = Path(temporary)
                home, repo, bin_dir = root / "home", root / "repo", root / "bin"
                for directory in (home, repo, bin_dir):
                    directory.mkdir()
                shutil.copy(OPENCODE.parent / "justfile", repo / "justfile")
                for relative in (
                    "AGENTS.global.md",
                    "dotfiles/tmux.conf",
                    "dotfiles/tmux-powerline/config.sh",
                    "dotfiles/tmux-powerline/themes/my-theme.sh",
                    "opencode/configs/rate-limit-fallback.json",
                    "opencode/agents/interactive.md",
                    "opencode/scripts/skill/config.toml",
                ):
                    destination = repo / relative
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy(OPENCODE.parent / relative, destination)
                (repo / "opencode/skills").mkdir()
                for command in ("bun", "uv"):
                    executable = bin_dir / command
                    executable.write_text("#!/bin/sh\nexit 0\n")
                    executable.chmod(0o755)
                config = home / ".config/opencode"
                if existing:
                    config.mkdir(parents=True)
                    (config / "custom.json").write_text("user configuration")
                env = {
                    "HOME": str(home),
                    "REPO": str(repo),
                    "PATH": f"{bin_dir}{os.pathsep}{os.environ['PATH']}",
                }
                for recipe in ("install-plugins", "install", "install-plugins"):
                    result = subprocess.run(
                        ["just", recipe],
                        cwd=repo,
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


if __name__ == "__main__":
    unittest.main()
