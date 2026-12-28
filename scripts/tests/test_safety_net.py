import json
import os
import subprocess
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


class SafetyNetTest(unittest.TestCase):
    def setUp(self):
        home = tempfile.TemporaryDirectory()
        self.addCleanup(home.cleanup)
        self.rules = Path(home.name) / ".cc-safety-net/rules"
        self.local = self.rules / "user-rules/rulebook.json"
        self.local.parent.mkdir(parents=True)

    def install(self, rules):
        book = {
            "name": "user-rules",
            "rulebook_version": 1,
            "version": "1.4.0",
            "allowed_commands": sorted({rule["command"] for rule in rules}),
            "rules": rules,
        }
        self.local.write_text(json.dumps(book))
        return subprocess.run(
            ["just", "install-safety-net"], cwd=ROOT,
            env={**os.environ, "HOME": str(self.rules.parent.parent)},
            text=True, stderr=subprocess.PIPE,
        )

    def test_every_match_delivers_its_policy_without_a_lookup(self):
        cases = [
            ("block-find", "find", "-name", "fd --glob NAME ROOT", "cli-tool-routing"),
            ("block-gh-issue-delete", "gh", "delete", "gh issue close NUMBER", "closing-and-reopening"),
            ("block-git-reset", "git", "--hard", "literal request", "destructive-git-operations"),
            ("block-rm", "rm", "-rf", "trash <path>", "recoverable-deletion"),
            ("block-trash-empty", "trash-empty", "trash-empty", "recover", "emptying-the-trash"),
            ("block-npm", "npm", "npm", "bun", "packages-and-privileges"),
            ("block-pip", "pip", "pip", "uv", "packages-and-privileges"),
            ("block-pip3", "pip3", "pip3", "uv", "packages-and-privileges"),
        ]
        rules = [
            {"name": name, "command": cmd, "block_args": [arg], "reason": "See policy."}
            for name, cmd, arg, _, _ in cases
        ]
        self.install(rules).check_returncode()
        installed = json.loads(self.local.read_text())["rules"]
        native = json.loads((self.rules.parent / "policy.json").read_text())
        for before, rule, case in zip(rules, installed, cases, strict=True):
            intent = "manual_only" if before["command"] in ("git", "trash-empty") else "use_alternative"
            self.assertEqual(rule, {**before, "intent": intent, "reason": rule["reason"]})
            self.check_policy(rule, case[3], case[4])
            if rule["command"] == "git":
                messages = native["destructive_command_protection"]["messages"]
                self.assertEqual(messages["git.reset-hard"]["reason"], rule["reason"])
                self.assertIn("### Recovering an old state", rule["reason"])

        for name in ("manual-builds", "manual-build-tools"):
            book = json.loads((self.rules / name / "rulebook.json").read_text())
            self.assertGreater(len(book["rules"]), 0)
            for rule in book["rules"]:
                self.check_policy(rule, "just --list", "public-vs-private-discipline")

    def check_policy(self, rule, action, anchor):
        body, reference = rule["reason"].split("\n~/ai/")
        path, section = reference.split("#")
        self.assertEqual(section, anchor)
        self.assertIn(action, body)
        self.assertIn(body, (ROOT / path).read_text())

    def test_just_reports_unresolved_shell_directory_with_policy(self):
        event = {"cwd": str(ROOT), "tool_input": {"cmd": 'cd "$dir" && just check-workflow-definitions'}}
        result = subprocess.run(
            ["uv", "run", "--python", "/usr/bin/python3", "--locked", "--script", ROOT / "hooks/just-privacy.py"],
            input=json.dumps(event), text=True, capture_output=True, check=True,
            env={**os.environ, "HOME": str(self.rules.parent.parent)},
        )
        decision = json.loads(result.stdout)["hookSpecificOutput"]
        self.assertEqual(decision["permissionDecision"], "deny")
        self.install([]).check_returncode()
        policy = json.loads((self.rules / "manual-builds/rulebook.json").read_text())["rules"][0]["reason"]
        self.assertEqual(decision["permissionDecisionReason"],
                         "Cannot resolve the Just working directory. Use a literal path for cd or workdir.\n" + policy)

    def test_unmapped_rule_leaves_previous_install_in_place(self):
        rule = {"name": "block-new", "command": "git", "block_args": ["new"], "reason": "See policy."}
        result = self.install([rule])
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("user-rules/block-new", result.stderr)
        self.assertEqual(json.loads(self.local.read_text())["rules"], [rule])
        self.assertEqual(list(self.rules.iterdir()), [self.local.parent])


if __name__ == "__main__":
    unittest.main()
