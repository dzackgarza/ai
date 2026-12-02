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
for relative, matcher in (
    (".claude/settings.json", "Bash"),
    (".codex/hooks.json", "Bash|exec_command|shell_command|local_shell|shell"),
):
    path = (Path.home() / relative).resolve()
    settings = json.loads(path.read_text()) if path.exists() else {}
    groups = settings.setdefault("hooks", {}).setdefault("PreToolUse", [])
    entry = {"matcher": matcher, "hooks": [{"type": "command", "command": command}]}
    if entry not in groups:
        groups.append(entry)
        path.parent.mkdir(parents=True, exist_ok=True)
        with NamedTemporaryFile("w", dir=path.parent, delete=False) as output:
            json.dump(settings, output, indent=2, ensure_ascii=False)
            output.write("\n")
        if path.exists():
            shutil.copymode(path, output.name)
        os.replace(output.name, path)
