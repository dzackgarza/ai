"""Check the fallback chain against the authoritative provider fragments and scores."""

import json
import re
import unittest
from pathlib import Path

OPENCODE = Path(__file__).resolve().parents[2]
CONFIGS = OPENCODE / "configs"


class RateLimitFallbackTest(unittest.TestCase):
    def test_chain_contains_all_whitelisted_models_in_score_order(self) -> None:
        whitelisted = {
            f"{fragment.stem}/{model}"
            for fragment in (CONFIGS / "providers").glob("*.json")
            for model in json.loads(fragment.read_text()).get("whitelist", [])
        }
        scores = {}
        score_table = (CONFIGS / "providers/notes/model-scores.md").read_text().split(
            "## Scores\n", 1
        )[1]
        for row in score_table.splitlines():
            cells = row.split("|")
            if len(cells) > 4 and cells[1].strip().isdigit():
                for model in re.findall(r"`([^`]+)`", cells[3]):
                    scores[model] = int(cells[1])

        config = json.loads((CONFIGS / "rate-limit-fallback.json").read_text())
        chain = [
            f"{entry['providerID']}/{entry['modelID']}"
            for entry in config["fallbackModels"]
        ]
        self.assertTrue(config["enabled"])
        self.assertEqual(len(chain), len(set(chain)))
        self.assertEqual(set(chain), whitelisted)
        self.assertTrue(whitelisted <= scores.keys())
        ranked = [scores[model] for model in chain]
        self.assertEqual(ranked, sorted(ranked, reverse=True))


if __name__ == "__main__":
    unittest.main()
