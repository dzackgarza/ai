# /// script
# requires-python = ">=3.11"
# dependencies = ["bashlex==0.18"]
# ///
import json
import os
import re
import shlex
import subprocess
import sys
from pathlib import Path

import bashlex

JUSTFILE_NAMES = ("justfile", "Justfile", ".justfile")
CARGO_BANNED = frozenset({"build", "test", "check", "clippy", "nextest", "bench", "doc", "install", "b", "t", "c"})
GO_BANNED = frozenset({"build", "test", "vet", "install"})
DOCKER_BANNED = frozenset({"build", "buildx"})
PYTHON_MOD_BANNED = frozenset({"pytest", "unittest", "mypy", "basedpyright", "pyright", "ruff", "build", "pip"})
DIRECT_BANNED = frozenset({
    "pytest", "vitest", "jest", "mocha", "playwright", "tsc", "eslint", "biome",
    "prettier", "mypy", "basedpyright", "pyright", "ruff", "make", "cmake", "ninja", "maturin",
})
SCRIPT_BANNED_RE = re.compile(r"(^|[:_-])(build|test|tests|lint|typecheck|check|verify|ci|fmt|format)($|[:_-])", re.IGNORECASE)
WATCHED_RE = re.compile(
    r"\b(just|cargo|rustc|bun|bunx|npm|npx|pnpm|yarn|node|pytest|vitest|jest|mocha|"
    r"playwright|tsc|vite|tauri|eslint|biome|prettier|mypy|basedpyright|pyright|ruff|"
    r"make|cmake|ninja|go|docker|maturin|python|python3|uv|uvx)\b"
)


def find_justfile(cwd):
    current = cwd.resolve()
    while True:
        for name in JUSTFILE_NAMES:
            candidate = current / name
            if candidate.is_file():
                return candidate
        if (current / ".git").exists() or current.parent == current:
            return None
        current = current.parent


def deny_manual(desc, justfile):
    raise ValueError(
        f"Manual build/test command {desc!r} is blocked because {justfile} owns this repository. "
        "Use a public focused `just` recipe (see `just --list`) for single-file/single-case feedback, "
        "or commit and push so Git hooks and CI run builds and suites. "
        "Do not bypass the justfile or make private recipes public."
    )


def first_positional(words, value_flags=frozenset()):
    i = 0
    while i < len(words):
        token = words[i]
        if token == "--":
            return words[i + 1] if i + 1 < len(words) else None
        if token.startswith("-"):
            flag = token.split("=", 1)[0]
            if "=" not in token and flag in value_flags:
                i += 2
            else:
                i += 1
            continue
        return token
    return None


def check_manual_command(command, words, cwd):
    justfile = find_justfile(cwd)
    if justfile is None:
        return
    if command in DIRECT_BANNED:
        if any(w in {"--version", "-V", "--help", "-h"} for w in words):
            return
        deny_manual(command, justfile)
    if command == "rustc":
        if any(w in {"--version", "-V", "--help", "-h", "--print"} for w in words):
            return
        deny_manual("rustc", justfile)
    if command == "cargo":
        sub = first_positional(words, frozenset({"-C", "--color", "--config", "--target-dir", "--manifest-path"}))
        if sub in CARGO_BANNED:
            deny_manual(f"cargo {sub}", justfile)
    elif command == "bun":
        sub = first_positional(words, frozenset({"--cwd", "-c", "--config", "--env-file"}))
        if sub in {"test", "build"}:
            deny_manual(f"bun {sub}", justfile)
        if sub == "run":
            idx = words.index("run") + 1
            script = first_positional(words[idx:], frozenset({"--cwd", "--filter"}))
            if script and SCRIPT_BANNED_RE.search(script):
                deny_manual(f"bun run {script}", justfile)
    elif command in {"npm", "pnpm", "yarn"}:
        sub = first_positional(words, frozenset({"--prefix", "-C", "--dir", "--cwd"}))
        if sub in {"test", "t", "build", "lint", "typecheck"}:
            deny_manual(f"{command} {sub}", justfile)
        if sub == "run":
            idx = words.index("run") + 1
            script = first_positional(words[idx:])
            if script and SCRIPT_BANNED_RE.search(script):
                deny_manual(f"{command} run {script}", justfile)
        elif command == "yarn" and sub and SCRIPT_BANNED_RE.search(sub):
            deny_manual(f"yarn {sub}", justfile)
    elif command == "node":
        for w in words:
            if w == "--":
                break
            if w == "--test" or w.startswith("--test-"):
                deny_manual("node --test", justfile)
    elif command in {"vite", "tauri"}:
        sub = first_positional(words)
        if sub == "build":
            deny_manual(f"{command} build", justfile)
    elif command == "go":
        sub = first_positional(words)
        if sub in GO_BANNED:
            deny_manual(f"go {sub}", justfile)
    elif command == "docker":
        sub = first_positional(words, frozenset({"-H", "--host", "--context", "--config"}))
        if sub in DOCKER_BANNED:
            deny_manual(f"docker {sub}", justfile)
    elif command == "python" or command.startswith("python3"):
        for i, w in enumerate(words):
            if w == "-m" and i + 1 < len(words):
                mod = words[i + 1].split(".", 1)[0]
                if mod in PYTHON_MOD_BANNED:
                    deny_manual(f"{command} -m {words[i + 1]}", justfile)
                break
            if w.startswith("-m") and len(w) > 2:
                mod = w[2:].split(".", 1)[0]
                if mod in PYTHON_MOD_BANNED:
                    deny_manual(f"{command} -m {w[2:]}", justfile)
                break
            if not w.startswith("-"):
                break


def just_recipes(argv, cwd, environ):
    lookup = []
    selection_options = {
        "-f": "--justfile", "--justfile": "--justfile", "-d": "--working-directory",
        "--working-directory": "--working-directory", "--ceiling": "--ceiling",
        "--justfile-name": "--justfile-name",
    }
    display = {
        "--list", "-l", "--summary", "--show", "-s", "--usage", "--dump", "--json",
        "--help", "-h", "--version", "-V", "--groups", "--variables", "--evaluate",
        "--completions", "--man", "--changelog", "--fmt", "--init", "--edit", "-e",
        "--clean", "--choose", "--command", "-c",
    }
    while argv:
        token = argv[0]
        if token == "--":
            argv.pop(0)
            break
        if not token.startswith("-"):
            if re.match(r"^[\w-]+=", token):
                argv.pop(0)
                continue
            break
        argv.pop(0)
        option, sep, value = token.partition("=")
        if option in display:
            return
        if token.startswith(("-f", "-d")) and not token.startswith("--") and len(token) > 2:
            option, sep, value = token[:2], "=", token[2:]
        if option in selection_options:
            lookup.extend([selection_options[option], os.path.expanduser(value if sep else argv.pop(0))])
        elif option in {"-g", "--global-justfile", "--unstable"}:
            lookup.append(option)
        elif option == "--set":
            del argv[:2]
        elif option in {"--color", "--jobs", "--shell", "--shell-arg", "--tempdir",
                        "--dotenv-path", "-E", "--dotenv-filename", "-F", "--timestamp-format",
                        "--alias-style", "--chooser", "--command-color", "--cygpath",
                        "--dotenv-command", "--dump-format", "--evaluate-format", "--group",
                        "--indentation", "--list-heading", "--list-prefix"} and not sep:
            argv.pop(0)
        elif not option.startswith("--") and not re.fullmatch("-[nvqu]+", option):
            raise ValueError(f"Cannot resolve Just option {option!r}. Spell out the option.")
    if argv and "/" in argv[0]:
        directory, name = os.path.split(argv.pop(0))
        cwd = cwd / directory
        if name:
            argv.insert(0, name)
    if "-" in lookup or any("$" in item for item in lookup):
        raise ValueError("Use a literal justfile path so its recipe visibility can be checked.")
    result = subprocess.run(["just", *lookup, "--json"], cwd=cwd, env=environ,
                            capture_output=True, text=True)
    if result.returncode:
        raise ValueError(result.stderr.strip())
    root = json.loads(result.stdout)
    while True:
        module = root
        path = argv.pop(0).split("::") if argv else []
        while path and path[0] in module["modules"]:
            module = module["modules"][path.pop(0)]
            if not path and argv:
                path = argv.pop(0).split("::")
        name = path[0] if path else module["first"]
        alias = module["aliases"].get(name)
        if alias:
            if name.startswith("_") or "private" in alias["attributes"]:
                raise ValueError(f"Private Just alias {name!r}. The commit, push and CI checks own it. Do not run it by another path and do not make it public.")
            name = alias["target"]
        recipe = module["recipes"].get(name)
        if not recipe:
            raise ValueError(f"Cannot resolve Just recipe {name!r} in {module['source']}.")
        if recipe["private"]:
            raise ValueError(f"Private Just recipe {name!r} in {module['source']}. The commit, push and CI checks own it. Do not run it by another path and do not make it public.")
        params = recipe["parameters"]
        options = {k: p for p in params for k in (p["short"], p["long"]) if k}
        positional = [p for p in params if not (p["short"] or p["long"])]
        while argv:
            arg = argv[0]
            if options and arg == "--":
                argv.pop(0)
                options = {}
            elif options and arg.startswith("-") and arg != "-":
                switch, equal, _ = argv.pop(0).partition("=")
                names = [switch[2:]] if switch.startswith("--") else list(switch[1:])
                if not equal and not options[names[-1]]["flag"]:
                    argv.pop(0)
            elif positional:
                argv.pop(0)
                if positional[0]["kind"] == "singular":
                    positional.pop(0)
            else:
                break
        if not argv:
            return


def skip_wrapper_options(words, value_flags):
    while words and words[0].startswith("-"):
        token = words.pop(0)
        if token == "--":
            break
        flag = token.split("=", 1)[0]
        if "=" not in token and flag in value_flags and words:
            words.pop(0)


class ShellCommands(bashlex.ast.nodevisitor):
    def __init__(self, cwd, environ):
        self.cwd = cwd
        self.environ = environ

    def visitcommand(self, node, parts):
        words = [p.word for p in parts if p.kind == "word"]
        env = self.environ.copy()
        for part in parts:
            if part.kind == "assignment":
                key, value = part.word.split("=", 1)
                env[key] = value
        while words:
            command = Path(words.pop(0)).name
            if command in {"command", "exec", "env", "time", "nice", "nohup"}:
                if words[:1] == ["--"]:
                    words.pop(0)
                while words and "=" in words[0] and not words[0].startswith("-"):
                    key, value = words.pop(0).split("=", 1)
                    env[key] = value
                continue
            if command == "timeout":
                skip_wrapper_options(words, frozenset({"-k", "--kill-after", "-s", "--signal"}))
                if words:
                    words.pop(0)
                continue
            if command == "direnv" and words[:1] == ["exec"] and len(words) >= 2:
                words.pop(0)
                self.cwd = self.cwd / Path(words.pop(0)).expanduser()
                continue
            if command == "uv" and words[:1] == ["run"]:
                words.pop(0)
                skip_wrapper_options(words, frozenset({
                    "--project", "--directory", "--python", "-p", "--with", "--with-editable",
                    "--with-requirements", "--group", "--extra", "--package", "--env-file", "-C",
                }))
                continue
            if command in {"uvx", "bunx", "npx"}:
                skip_wrapper_options(words, frozenset({"--from", "--with", "--python", "-p", "--package"}))
                continue
            if command == "cd" and words:
                self.cwd = self.cwd / Path(words[-1]).expanduser()
            elif command == "just":
                just_recipes(words, self.cwd, env)
            elif command in {"bash", "sh", "zsh"} and len(words) >= 2 and "c" in words[0]:
                inspect(words[1], self.cwd, env)
            else:
                check_manual_command(command, words, self.cwd)
            break

    def visitcompound(self, node, list, redirects):
        if list and getattr(list[0], "word", "") == "(":
            visitor = ShellCommands(self.cwd, self.environ)
            for child in list[1:-1]:
                visitor.visit(child)
            return False


def inspect(command, cwd, environ):
    if WATCHED_RE.search(command):
        visitor = ShellCommands(cwd, environ)
        for node in bashlex.parse(command):
            visitor.visit(node)


if __name__ == "__main__":
    event = json.load(sys.stdin)
    tool = event["tool_input"]
    command = tool.get("command", tool.get("cmd", ""))
    if isinstance(command, list):
        command = shlex.join(command)
    try:
        inspect(command, Path(event["cwd"]) / (tool.get("workdir") or "."), os.environ)
    except (ValueError, OSError, IndexError, KeyError, NotImplementedError,
            bashlex.errors.ParsingError) as error:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse", "permissionDecision": "deny",
            "permissionDecisionReason": str(error),
        }}))
