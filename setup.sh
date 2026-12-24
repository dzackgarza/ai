#!/bin/sh
# setup.sh CLONE INPUT DIR: puts the inputs of one review into DIR.
set -eu
base=$(sed -n 's/^ *"base": "\([0-9a-f]*\)".*/\1/p' "$2/facts.json")
mkdir -p "$3/before" "$3/earlier" "$3/evidence" "$3/files"
cp -r "$2/." "$3/"
git -C "$1" archive "$base" | tar x -C "$3/before"
cd "$3"
python3 -I - <<'P'
import os
from pathlib import Path
top = Path("before").resolve()
for path in [p for p in top.rglob("*") if p.is_symlink()]:
    target = os.readlink(path)
    path.unlink()
    if not Path(os.path.normpath(path.parent / target)).is_relative_to(top):
        path.write_text(target)
for path in sorted(top.rglob("*"), reverse=True):
    if path.name in ("AGENTS.md", "CLAUDE.md", ".opencode", "opencode.json"):
        path.rename(path.with_name(path.name + ".candidate"))
P
cp -r before after
python3 -I - <<'P'
import subprocess
from pathlib import Path
# One patch per commit, in order.
text, parts = Path("contribution.patch").read_text(), []
for line in text.splitlines(keepends=True):
    if line.startswith("commit ") or not parts:
        parts.append("")
    parts[-1] += line
for part in parts:
    subprocess.run(["git", "apply", "--unsafe-paths", "--directory=after", "-"], input=part[part.index("diff --git"):].encode(), check=True)
P
chmod -R a-w before after
rm -f setup.sh
