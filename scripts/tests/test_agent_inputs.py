"""Exercise the repository's agent entry points on a clean checkout and on the host."""

import re
import subprocess
import unittest
from pathlib import Path

import yaml

from test_orchestrator_permissions import check_orchestrator, resolve

ROOT = Path(__file__).resolve().parents[2]
OPENCODE = ROOT / "opencode"


class AgentInputs(unittest.TestCase):
    def read_header(self, path):
        with path.open(encoding="utf-8") as stream:
            if stream.readline().rstrip() != "---":
                return {}
            lines = []
            for line in stream:
                if line.rstrip() == "---":
                    break
                lines.append(line)
            else:
                self.fail(f"{path}: unterminated YAML header")
        data = yaml.safe_load("".join(lines))
        self.assertIsInstance(data, dict, f"{path}: expected a mapping")
        return data

    def description(self, path, data):
        self.assertIsInstance(data.get("description"), str, f"{path}: supply a description")
        self.assertTrue(data["description"].strip(), f"{path}: empty description")
        return data["description"]

    def test_manual_agent_permissions(self):
        agents = sorted((OPENCODE / "agents").glob("*.md"))
        self.assertTrue(agents, "missing OpenCode agents")
        legacy = {"name", "permission", "tools", "prompt", "disable", "maxSteps", "temperature", "top_p"}
        for path in agents:
            with self.subTest(agent=path.name):
                data = self.read_header(path)
                self.description(path, data)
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
        data = self.read_header(OPENCODE / "agents/orchestrator.md")
        check_orchestrator(self, data["permissions"], ROOT)

    def test_planner_can_prepare_a_feature_without_implementing_it(self):
        rules = self.read_header(OPENCODE / "agents/plan.md")["permissions"]
        for action, resource in (
            ("read", "src/reader.py"),
            ("edit", "specs/001-reading/plan.json"),
            ("edit", "specs/001-reading/spec.json"),
            ("edit", "specs/001-reading/design.json"),
            ("edit", "specs/001-reading/review.json"),
            ("shell", "speckit setup-plan"),
            ("shell", "speckit prerequisites --require-spec --require-tasks"),
            ("shell", "speckit validate specs/001-reading/plan.json"),
            ("edit", "specs/001-reading/contracts/api.yaml"),
            ("edit", ".lavish/reading.html"),
            ("shell", "speckit-flow planning show current"),
            ("shell", ".specify/scripts/bash/setup-plan.sh --json"),
            ("shell", "itree tree owner/project"),
            ("shell", "itree work owner/project#1"),
            ("shell", "lake --quiet exe policy route"),
            ("subagent", "explore"),
        ):
            self.assertEqual(resolve(rules, action, resource), "allow", (action, resource))
        for action, resource in (
            ("edit", "specs/001-reading/tasks.md"),
            ("edit", "src/reader.py"),
            ("edit", "tests/test_reader.py"),
            ("edit", "pyproject.toml"),
            ("edit", ".github/workflows/tests.yml"),
            ("shell", "git commit -m change"),
            ("shell", "printf changed > reader.py"),
            ("subagent", "general"),
            ("opencode_api", "POST /api/session"),
        ):
            self.assertEqual(resolve(rules, action, resource), "deny", (action, resource))

    def skill_files(self):
        files = subprocess.check_output(
            ["git", "ls-files", "-z", "--cached", "--others", "--exclude-standard", "--",
             "opencode/skills/*.md", "spec-kit/extensions/*/skills/*.md"],
            cwd=ROOT,
            text=True,
        )
        paths = {ROOT / name for name in files.split("\0") if name}
        self.assertTrue(any(p.name == "SKILL.md" for p in paths), "no repository skills discovered")
        return sorted(paths)

    def test_skill_links(self):
        vault = OPENCODE / "skills"
        wiki = re.compile(r"\[\[([a-z0-9_-]+/[\w./-]+)(?=[#|\]])")
        relative = re.compile(r"\]\(((?:[\w.-]+/)+[\w.-]+\.md)(?=[#)])")
        for path in self.skill_files():
            fence = None
            for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
                marker = re.match(r"^\s*(`{3,}|~{3,})", line)
                if fence:
                    if line.strip().startswith(fence) and not line.strip().strip(fence[0]):
                        fence = None
                    continue
                if marker:
                    fence = marker[1]
                    continue
                targets = [vault / f"{key.removesuffix('.md')}.md" for key in wiki.findall(line)]
                targets.extend(path.parent / key for key in relative.findall(line))
                for target in targets:
                    with self.subTest(source=str(path.relative_to(ROOT)), line=number):
                        if target.is_file():
                            continue
                        external_uninstalled = any(
                            p.is_symlink() and not p.exists() and not p.resolve().is_relative_to(ROOT)
                            for p in target.parents
                        )
                        if external_uninstalled:
                            continue
                        self.fail(f"Missing skill reference {target}. Link to its current source.")

    def test_repository_skill_triggers(self):
        vault = OPENCODE / "skills"
        for path in self.skill_files():
            with self.subTest(skill=str(path.relative_to(ROOT))):
                entry = path.name == "SKILL.md"
                data = self.read_header(path)
                if not entry and "name" not in data:
                    continue
                if entry:
                    self.assertEqual((vault / path.parent.name / "SKILL.md").resolve(), path,
                                     "restore the vault link to the extension skill")
                    self.assertEqual(data.get("name"), path.parent.name, "use the directory name")
                    self.assertRegex(data["name"], r"^[a-z0-9]+(?:-[a-z0-9]+)*$")
                description = self.description(path, data)
                self.assertLessEqual(len(description), 160, "shorten the trigger to 160 characters")
                self.assertRegex(description, r"^Use when \S", "begin with 'Use when' and the task")
                self.assertNotRegex(description, r"[.!?]\s+[A-Z]|[\r\n]", "use a single sentence")

    def test_command_handoffs(self):
        for directory in (ROOT / ".specify/commands", ROOT / ".opencode/commands"):
            commands = {p.stem: p for p in directory.glob("*.md")}
            self.assertTrue(commands, f"no commands in {directory}")
            for name, path in commands.items():
                with self.subTest(directory=directory, command=name):
                    data = self.read_header(path)
                    self.description(path, data)
                    for handoff in data.get("handoffs", []):
                        self.assertIn(handoff["agent"], commands, "restore the target or correct the handoff")

    def test_shared_policy_entry_points(self):
        source = ROOT / "AGENTS.global.md"
        for entry in ("AGENTS.md", "CLAUDE.md", "opencode/AGENTS.md"):
            with self.subTest(entry=entry):
                self.assertEqual((ROOT / entry).resolve(strict=True), source,
                                 "link to AGENTS.global.md instead of copying its rules")


if __name__ == "__main__":
    unittest.main()
