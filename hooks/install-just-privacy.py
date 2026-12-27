import json
import os
import shlex
import shutil
from pathlib import Path
from tempfile import NamedTemporaryFile

script = Path(__file__).resolve().with_name("just-privacy.py")
answer = Path.home() / ".local/bin/submit-answer"
target = script.with_name("socratic_stop.py")
answer.parent.mkdir(parents=True, exist_ok=True)
if answer.resolve() != target:
    answer.symlink_to(target)
uv = shutil.which("uv")
if uv is None:
    raise SystemExit("Install uv before registering the Just hook.")
command = shlex.join([uv, "run", "--python", "/usr/bin/python3", "--locked", "--script", str(script)])
stop_command = shlex.join(["python3", str(script.with_name("unfinished-work.py"))])
limit_command = f'cat {shlex.quote(str(script.with_name("command-limit.sh")))} > "$CLAUDE_ENV_FILE"'
narration_command = shlex.join(["python3", str(script.with_name("process-narration.py"))])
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
    (".claude/settings.json", "Stop", "", stop_command),
    (".claude/settings.json", "Stop", "", narration_command),
    (".codex/hooks.json", "Stop", "", stop_command + " --codex"),
    (".codex/hooks.json", "Stop", "", narration_command + " --codex"),
):
    path = (Path.home() / relative).resolve()
    settings = json.loads(path.read_text()) if path.exists() else {}
    groups = settings.setdefault("hooks", {}).setdefault(event, [])
    entry = {"matcher": matcher, "hooks": [{"type": "command", "command": hook_command}]}
    previous = groups.copy()
    if event == "PreToolUse":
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
            if not command_line.startswith("python3 "):
                continue
            args = shlex.split(command_line)
            if len(args) != len(expected) or args[2:] != expected[2:]:
                continue
            if Path(args[1]).resolve() != Path(expected[1]):
                continue
            if registered:
                groups.remove(group)
            registered = True
        if not registered:
            groups.append(entry)
    elif entry not in groups:
        groups.append(entry)
    if groups != previous:
        write_json_atomic(path, settings)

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
