import json
import os
import shlex
import shutil
from pathlib import Path
from tempfile import NamedTemporaryFile

script = Path(__file__).resolve().with_name("just-privacy.py")
uv = shutil.which("uv")
if uv is None:
    raise SystemExit("Install uv before registering the Just hook.")
command = shlex.join([uv, "run", "--locked", "--script", str(script)])
stop_command = shlex.join(["python3", str(script.with_name("unfinished-work.py"))])
limit_command = f'cat {shlex.quote(str(script.with_name("command-limit.sh")))} > "$CLAUDE_ENV_FILE"'
narration_command = shlex.join(["python3", str(script.with_name("process-narration.py"))])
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
    if entry not in groups:
        groups.append(entry)
        path.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile("w", dir=path.parent, delete=False) as output:
            json.dump(settings, output, indent=2, ensure_ascii=False)
            output.write("\n")
        if path.exists():
            shutil.copymode(path, output.name)
        os.replace(output.name, path)
