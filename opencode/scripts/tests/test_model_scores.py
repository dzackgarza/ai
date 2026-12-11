import json
import re
import unittest
from pathlib import Path

OPENCODE = Path(__file__).resolve().parents[2]
CONFIGS = OPENCODE / "configs"


class ModelScoreTest(unittest.TestCase):
    def test_scores_use_source_values_and_order_the_fallback_chain(self) -> None:
        expected = {
            "Kimi K3.1 Pro": 47,
            "Muse Ember 1.1": 41,
            "DeepSeek V4.1 Flash": 32,
            "GLM 5.3": 32,
            "Inkling 2 Small": 31,
            "MiniMax M3.1 Flash": 29,
            "Step 5 Preview": 29,
            "Hunyuan HY4 Flash": 31,
            "GLM 5.3 Flash": 28,
            "MiMo V2.6 Flash": 27,
            "Mistral Large 4": 26,
            "Big Pickle": 40,
            "Glyph Cluster": 40,
            "Iceman": 40,
            "Seaglass Alpha": 40,
            "Muse Spark Open": 25,
            "Beam": 18,
            "OpenRouter Free router": 14,
            "MiMo V2.5": 12,
        }
        score_table = (
            (CONFIGS / "providers/notes/model-scores.md")
            .read_text()
            .split("## Scores\n", 1)[1]
        )
        by_name: dict[str, int] = {}
        by_id: dict[str, tuple[int, str]] = {}
        for row in score_table.splitlines():
            cells = row.split("|")
            if len(cells) > 4 and cells[1].strip().isdigit():
                name = cells[2].strip()
                score = int(cells[1])
                if name in expected:
                    by_name[name] = score
                for model in re.findall(r"`([^`]+)`", cells[3]):
                    by_id[model] = (score, name)
        self.assertEqual(by_name, expected)

        whitelisted = set()
        for fragment in (CONFIGS / "providers").glob("*.json"):
            provider = json.loads(fragment.read_text())
            allowed = set(provider.get("whitelist") or provider.get("models", {}))
            allowed.difference_update(provider.get("blacklist") or [])
            for model in allowed:
                qualified = f"{fragment.stem}/{model}"
                whitelisted.add(qualified)
                score, name = by_id[qualified]
                self.assertEqual(provider["models"][model]["name"], f"[{score}] {name}")

        config = json.loads((CONFIGS / "rate-limit-fallback.json").read_text())
        chain = config["fallback_models"]
        self.assertEqual(set(chain), whitelisted)
        ranked = [by_id[model][0] for model in chain]
        self.assertEqual(ranked, sorted(ranked, reverse=True))


if __name__ == "__main__":
    unittest.main()
