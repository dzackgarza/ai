"""Independent reviewers from the usage-limits report on the machine that will run them."""

import json
import subprocess
import unittest
from pathlib import Path

WORKFLOWS = Path(__file__).resolve().parents[2] / "spec-kit/workflows"
FLOW = WORKFLOWS / "formal/.lake/build/bin/flow"
KIMI = "moonshotai/kimi-k3.1-pro"
DEEPSEEK = "deepseek/deepseek-v4.1-flash"


def window(used, model=None, label="5h"):
    return {"identifier": label, "model": model, "pct_used": used, "is_exhausted": used >= 100}


def pool(provider, *rows, status="ok"):
    return {"provider": provider, "status": status, "rows": rows}


class ReviewerTests(unittest.TestCase):
    def plan(self, providers, **facts):
        snapshot = {"providers": providers, "clients": ["agy", "codex", "claude", "opencode"], **facts}
        reply = subprocess.run(
            [FLOW, "decide", "reviewers"], input=json.dumps(snapshot), text=True, capture_output=True
        )
        self.assertEqual(reply.returncode, 0, reply.stderr)
        return json.loads(reply.stdout)["ok"]

    def test_host_with_unreadable_codex_and_a_nearly_spent_gemini_week(self):
        providers = [
            pool("antigravity", window(8, "Gemini Models"), window(99, "Gemini Models", "Weekly"),
                 window(0, "Claude and GPT models"), window(87, "Claude and GPT models", "Weekly")),
            pool("claude", status="error"),
            pool("codex", status="error"),
            pool("openmath", window(0), window(0, label="7d")),
        ]
        plan = self.plan(providers)
        self.assertEqual([(r["client"], r["remaining"]) for r in plan],
                         [("opencode", 100), ("opencode", 100), ("agy", 13), ("agy", 1)])
        self.assertEqual([r["model"] for r in plan[:2]], [KIMI, DEEPSEEK])

    def test_exhaustion_is_specific_to_the_pool_and_model(self):
        providers = [
            pool("antigravity", window(100, "Gemini Models"), window(12, "Claude and GPT models")),
            pool("claude", window(12), window(100, "Opus"), window(100, label="Claude (API Spend)")),
            pool("codex", window(67, label="Codex (7d)")),
            pool("openmath", window(1), window(100, label="7d")),
        ]
        self.assertEqual([r["client"] for r in self.plan(providers)], ["agy", "claude", "codex"])
        self.assertEqual([r["client"] for r in self.plan(providers, exhausted=["antigravity/claude"])],
                         ["claude", "codex"])
        self.assertEqual(self.plan(providers, clients=[]), [])

    def test_ambiguity_errors_unknown_and_missing_limits_do_not_provision(self):
        providers = [
            pool("antigravity", window(10, "Other Models")),
            pool("codex", window(1)), pool("codex", window(100)),
            pool("claude", window(0), status="rate_limited"),
            pool("openmath", {"pct_used": None}), pool("chatgpt-pro", window(0)),
        ]
        self.assertEqual(self.plan(providers), [])
        self.assertEqual(self.plan([pool("codex"), pool("openmath", {**window(17), "is_exhausted": True})]), [])

    def test_writer_and_prior_reader_do_not_fill_the_second_seat(self):
        providers = [pool("openmath", window(10))]
        self.assertEqual(self.plan(providers, writers=["Kimi K3.1 Pro <a@example.invalid>"], used=[DEEPSEEK]), [])
        plan = self.plan(providers, used=[KIMI])
        self.assertEqual([r["model"] for r in plan], [DEEPSEEK])
        self.assertEqual(self.plan(providers, exhausted=["openmath"]), [])


if __name__ == "__main__":
    unittest.main()
