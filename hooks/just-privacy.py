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

from safety_net import just_policy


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
            raise ValueError(f"Cannot resolve Just option {option!r}.")
    if argv and "/" in argv[0]:
        directory, name = os.path.split(argv.pop(0))
        cwd = cwd / directory
        if name:
            argv.insert(0, name)
    if "$" in str(cwd) or "`" in str(cwd):
        raise ValueError("Cannot resolve the Just working directory. Use a literal path for cd or workdir.")
    if "-" in lookup or any("$" in item for item in lookup):
        raise ValueError("Cannot determine recipe visibility from this justfile path.")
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
                raise ValueError(f"Private Just alias {name!r}.")
            name = alias["target"]
        recipe = module["recipes"].get(name)
        if not recipe:
            raise ValueError(f"Cannot resolve Just recipe {name!r} in {module['source']}.")
        if recipe["private"]:
            raise ValueError(f"Private Just recipe {name!r} in {module['source']}.")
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
                while words and words[0].startswith("-"):
                    words.pop(0)
                if words:
                    words.pop(0)
                continue
            if command == "cd" and words:
                self.cwd = self.cwd / Path(words[-1]).expanduser()
            if command == "just":
                just_recipes(words, self.cwd, env)
            if command in {"bash", "sh", "zsh"} and len(words) >= 2 and "c" in words[0]:
                inspect(words[1], self.cwd, env)
            break

    def visitcompound(self, node, list, redirects):
        if list and getattr(list[0], "word", "") == "(":
            visitor = ShellCommands(self.cwd, self.environ)
            for child in list[1:-1]:
                visitor.visit(child)
            return False


def inspect(command, cwd, environ):
    if "just" in command:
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
        reason = f"{error}\n{just_policy()}"
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse", "permissionDecision": "deny",
            "permissionDecisionReason": reason,
        }}))
