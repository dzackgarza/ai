"""Exercise the repository's agent entry points on a clean checkout and on the host."""

import subprocess
import unittest
from pathlib import Path

import yaml

from test_orchestrator_permissions import check_orchestrator

ROOT = Path(__file__).resolve().parents[2]
OPENCODE = ROOT / "opencode"


class AgentInputs(unittest.TestCase):
    def frontmatter(self, path):
        with path.open(encoding="utf-8") as stream:
            self.assertEqual(stream.readline().rstrip(), "---", f"{path}: missing YAML header")
            lines = []
            for line in stream:
                if line.rstrip() == "---":
                    break
                lines.append(line)
            else:
                self.fail(f"{path}: unterminated YAML header")
        data = yaml.safe_load("".join(lines))
        self.assertIsInstance(data, dict, f"{path}: expected a mapping")
        self.assertIsInstance(data.get("description"), str, f"{path}: supply a description")
        self.assertTrue(data["description"].strip(), f"{path}: empty description")
        return data

    def test_manual_agent_permissions(self):
        agents = sorted((OPENCODE / "agents").glob("*.md"))
        self.assertTrue(agents, "missing OpenCode agents")
        legacy = {"name", "permission", "tools", "prompt", "disable", "maxSteps", "temperature", "top_p"}
        for path in agents:
            with self.subTest(agent=path.name):
                data = self.frontmatter(path)
                self.assertFalse(legacy.intersection(data), "remove V1 keys and use V2 permissions")
                self.assertIn(data.get("mode"), {"primary", "subagent", "all"})
                rules = data.get("permissions")
                self.assertIsInstance(rules, list, "declare the agent's own permissions")
                self.assertTrue(rules, "empty permissions")
                for rule in rules:
                    self.assertIsInstance(rule, dict)
                    for key in ("action", "resource", "effect"):
                        self.assertIsInstance(rule.get(key), str, f"{rule}: missing or invalid {key}")
                        self.assertTrue(rule[key].strip(), f"{rule}: empty {key}")

    def test_declared_orchestrator_permissions(self):
        data = self.frontmatter(OPENCODE / "agents/orchestrator.md")
        check_orchestrator(self, data["permissions"], ROOT)

    def test_repository_skill_triggers(self):
        vault = OPENCODE / "skills"
        files = subprocess.check_output(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--", "*/SKILL.md"],
            cwd=ROOT,
            text=True,
        )
        owned = {ROOT / name for name in files.split("\0") if name}
        paths = [p for p in vault.glob("*/SKILL.md") if p.resolve() in owned]
        self.assertTrue(paths, "no repository skills discovered")
        for path in sorted(paths):
            with self.subTest(skill=path.parent.name):
                data = self.frontmatter(path)
                self.assertEqual(data.get("name"), path.parent.name, "use the directory name")
                self.assertRegex(data["name"], r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
                description = data["description"]
                self.assertLessEqual(len(description), 160, "shorten the trigger to 160 characters")
                self.assertRegex(description, r"^Use when \S", "begin with 'Use when' and the task")
                self.assertNotRegex(description, r"[.!?]\s+[A-Z]|[\r\n]", "use a single sentence")

    def test_command_handoffs(self):
        for directory in (ROOT / ".specify/commands", ROOT / ".opencode/commands"):
            commands = {p.stem: p for p in directory.glob("*.md")}
            self.assertTrue(commands, f"no commands in {directory}")
            for name, path in commands.items():
                with self.subTest(directory=directory, command=name):
                    for handoff in self.frontmatter(path).get("handoffs", []):
                        self.assertIn(handoff["agent"], commands, "restore the target or correct the handoff")

    def test_shared_policy_entry_points(self):
        source = ROOT / "AGENTS.global.md"
        for entry in ("AGENTS.md", "CLAUDE.md", "opencode/AGENTS.md"):
            with self.subTest(entry=entry):
                self.assertEqual((ROOT / entry).resolve(strict=True), source,
                                 "link to AGENTS.global.md instead of copying its rules")


if __name__ == "__main__":
    unittest.main()
