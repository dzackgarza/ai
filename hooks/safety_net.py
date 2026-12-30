"""Embed the governing Markdown in each CC Safety Net decision."""

import json
import os
import shutil
import subprocess
from functools import cache
from pathlib import Path
from tempfile import NamedTemporaryFile

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / "dotfiles/cc-safety-net"
RULES = Path.home() / ".cc-safety-net/rules"

GIT = ("opencode/skills/git-guidelines/operations/operations.md#destructive-git-operations", "manual_only")
PACKAGES = ("docs/operating-constraints.md#packages-and-privileges", "use_alternative")
GIT_BUILTINS = (
    "git.checkout-force", "git.checkout-double-dash", "git.checkout-ref-path",
    "git.checkout-pathspec-from-file", "git.checkout-ambiguous",
    "git.switch-discard-changes", "git.switch-force", "git.restore-worktree",
    "git.restore-unstaged", "git.reset-hard", "git.reset-merge", "git.clean-force",
    "git.branch-force-delete",
)
USER_POLICIES = {
    "block-find": ("opencode/skills/system-conventions/SKILL.md#cli-tool-routing", "use_alternative"),
    "block-gh-issue-delete": ("opencode/skills/git-guidelines/issues.md#closing-and-reopening", "use_alternative"),
    "block-rm": ("docs/operating-constraints.md#recoverable-deletion", "use_alternative"),
    "block-trash-empty": ("docs/operating-constraints.md#emptying-the-trash", "manual_only"),
    "block-git-checkout-file-restore": GIT,
    "block-git-switch": GIT,
    "block-git-branch": GIT,
    "block-git-stash": GIT,
    "block-git-stash-pop": GIT,
    "block-git-reset": GIT,
    "block-git-clean": GIT,
    "block-git-restore": GIT,
    "block-npm": PACKAGES,
    "block-pip": PACKAGES,
    "block-pip3": PACKAGES,
}


@cache
def just_policy() -> str:
    path = "opencode/skills/justfile/SKILL.md"
    heading = "Public vs private discipline"
    text = (ROOT / path).read_text()
    body = text.partition(f"\n## {heading}\n")[2].partition("\n## ")[0].strip()
    if not body:
        raise ValueError(f"Expected a nonempty {heading} section in {path}")
    return f"{body}\n~/ai/{path}#{heading.lower().replace(' ', '-')}"


@cache
def sections(path: str) -> dict[str, str]:
    text = (ROOT / path).read_text()
    result = subprocess.run(
        ["pandoc", "--from=gfm+sourcepos", "--to=json"],
        input=text, text=True, stdout=subprocess.PIPE, check=True,
    )
    lines = text.splitlines()
    sections = {}
    active = []
    for block in json.loads(result.stdout)["blocks"]:
        if block["t"] != "Header":
            continue
        level, (anchor, _, attrs), _ = block["c"]
        start = int(dict(attrs)["data-pos"].split(":")[0]) - 1
        while active and active[-1][0] >= level:
            _, name, first = active.pop()
            sections[name] = "\n".join(lines[first:start]).strip()
        active.append((level, anchor, start + 1))
    for _, name, first in active:
        sections[name] = "\n".join(lines[first:]).strip()
    return sections


@cache
def feedback(policy: tuple[str, str]) -> dict[str, str]:
    source, intent = policy
    path, anchor = source.split("#")
    body = sections(path).get(anchor)
    if not body:
        raise ValueError(f"Expected a nonempty policy at {source}")
    return {"intent": intent, "reason": f"{body}\n~/ai/{source}"}


def write(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile("w", dir=path.parent, delete=False) as output:
        json.dump(data, output, indent=2, ensure_ascii=False)
        output.write("\n")
    if path.exists():
        shutil.copymode(path, output.name)
    os.replace(output.name, path)


def install() -> None:
    pending = {}
    names = ["manual-builds", "manual-build-tools"]
    for name in names:
        book = json.loads((SOURCE / "rules" / name / "matches.json").read_text())
        for rule in book["rules"]:
            rule.update(intent="use_alternative", reason=just_policy())
        pending[RULES / name / "rulebook.json"] = book

    local = RULES / "user-rules/rulebook.json"
    if local.exists():
        book = json.loads(local.read_text())
        for rule in book["rules"]:
            if rule["name"] not in USER_POLICIES:
                raise ValueError(f"Map user-rules/{rule['name']} to a policy before installing")
            rule.update(feedback(USER_POLICIES[rule["name"]]))
        pending[local] = book

    config = RULES / "rule.json"
    if config.exists():
        data = json.loads(config.read_text())
        sources = data.setdefault("rules", [])
        sources.extend(name for name in names if name not in sources)
        pending[config] = data

    native = RULES.parent / "policy.json"
    policy = json.loads(native.read_text()) if native.exists() else {"version": 1}
    messages = policy.setdefault("destructive_command_protection", {}).setdefault("messages", {})
    messages.update(dict.fromkeys(GIT_BUILTINS, feedback(GIT)))
    pending[native] = policy
    for path, data in pending.items():
        write(path, data)


if __name__ == "__main__":
    install()
