import json
import os
import shlex
import shutil
import sys
from pathlib import Path
from tempfile import NamedTemporaryFile

if sys.argv[1:] not in ([], ["--stop-only"]):
    raise SystemExit("Usage: install-just-privacy.py [--stop-only]")
stop_only = sys.argv[1:] == ["--stop-only"]
script = Path(__file__).resolve().with_name("just-privacy.py")
answer = Path.home() / ".local/bin/submit-answer"
target = script.parents[1] / "spec-kit/workflows/formal/.lake/build/bin/stop"
if not os.access(target, os.X_OK) or not shutil.which("sqlite3"):
    raise SystemExit("Build the Lean stop executable and install sqlite3 before registering Stop handlers.")
answer.parent.mkdir(parents=True, exist_ok=True)
if answer.resolve() != target:
    if answer.is_symlink() and answer.resolve() == script.with_name("socratic_stop.py"):
        with NamedTemporaryFile(dir=answer.parent) as tmp:
            link = Path(tmp.name + ".link")
            link.symlink_to(target)
            os.replace(link, answer)
    else:
        answer.symlink_to(target)
command = ""
if not stop_only:
    uv = shutil.which("uv")
    if uv is None:
        raise SystemExit("Install uv before registering the Just hook.")
    command = shlex.join([uv, "run", "--python", "/usr/bin/python3", "--locked", "--script", str(script)])
stop_command = shlex.join([str(target), str(script.with_name("unfinished-work.json"))])
limit_command = f'cat {shlex.quote(str(script.with_name("command-limit.sh")))} > "$CLAUDE_ENV_FILE"'
narration_command = shlex.join([str(target), str(script.with_name("process-narration.json"))])
agy_timeout_command = shlex.join(["python3", str(script.with_name("agy-command-timeout.py"))])


def write_json_atomic(path: Path, data: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with NamedTemporaryFile("w", dir=path.parent, delete=False) as output:
        json.dump(data, output, indent=2, ensure_ascii=False)
        output.write("\n")
    if path.exists():
        shutil.copymode(path, output.name)
    os.replace(output.name, path)


for relative, event, matcher, hook_command in (
    (".claude/settings.json", "PreToolUse", "Bash", command),
    (".codex/hooks.json", "PreToolUse", "Bash|exec_command|shell_command|local_shell|shell", command),
    (".claude/settings.json", "SessionStart", "", limit_command),
    (".claude/settings.json", "PreToolUse", "AskUserQuestion", stop_command + " --ask"),
    (".codex/hooks.json", "PreToolUse", "request_user_input|message_user", stop_command + " --codex --ask"),
    (".claude/settings.json", "Stop", "", stop_command),
    (".claude/settings.json", "Stop", "", narration_command),
    (".codex/hooks.json", "Stop", "", stop_command + " --codex"),
    (".codex/hooks.json", "Stop", "", narration_command + " --codex"),
):
    if stop_only and event != "Stop" and not hook_command.endswith(" --ask"):
        continue
    path = (Path.home() / relative).resolve()
    settings = json.loads(path.read_text()) if path.exists() else {}
    groups = settings.setdefault("hooks", {}).setdefault(event, [])
    entry = {"matcher": matcher, "hooks": [{"type": "command", "command": hook_command}]}
    previous = groups.copy()
    if event == "PreToolUse" and hook_command == command:
        groups[:] = [
            group for group in groups
            if not (
                group.get("matcher") == matcher
                and len(group["hooks"]) == 1
                and group["hooks"][0].get("command", "").endswith("/hooks/just-privacy.py")
            )
        ]
    if event == "Stop":
        expected = shlex.split(hook_command)
        registered = False
        for group in previous:
            if group.get("matcher", "") or len(group["hooks"]) != 1:
                continue
            command_line = group["hooks"][0].get("command", "")
            if not command_line:
                continue
            try:
                args = shlex.split(command_line)
            except ValueError:
                continue
            if len(args) != len(expected) or args[2:] != expected[2:]:
                continue
            config = Path(expected[1])
            supplied = Path(args[1]).resolve()
            legacy = args[0] == "python3" and supplied == config.with_suffix(".py")
            if not legacy and not (Path(args[0]).resolve() == target and supplied == config):
                continue
            if registered:
                groups.remove(group)
            elif legacy:
                groups[groups.index(group)] = entry
            registered = True
        if not registered:
            groups.append(entry)
    elif entry not in groups:
        groups.append(entry)
    if groups != previous:
        write_json_atomic(path, settings)

if stop_only:
    raise SystemExit(0)

agy_hooks_path = (Path.home() / ".gemini/config/hooks.json").resolve()
agy_hooks = json.loads(agy_hooks_path.read_text()) if agy_hooks_path.exists() else {}
agy_entry = {
    "PreToolUse": [
        {
            "matcher": "run_command",
            "hooks": [{"type": "command", "command": agy_timeout_command, "timeout": 5}],
        }
    ]
}
if agy_hooks.get("agy-command-timeout") != agy_entry:
    agy_hooks["agy-command-timeout"] = agy_entry
    write_json_atomic(agy_hooks_path, agy_hooks)
