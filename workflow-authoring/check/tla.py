#!/usr/bin/env python3
"""Ask TLC every question of an export and compare its answers with those of the workflow tool.

usage: tla.py TLA2TOOLS_JAR EXPORT...      EXPORT is a directory that `workflow export` wrote

The exit code is 0 if every answer agrees, 1 if one differs, and 2 if TLC could not answer.
"""
import json, pathlib, subprocess, sys, tempfile

# TLC's own exit codes: 0 no error found, 12 a safety property is violated.
MEANS = {0: "holds", 12: "broken"}


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    jar, worst = pathlib.Path(sys.argv[1]).resolve(), 0
    for export in map(pathlib.Path, sys.argv[2:]):
        tla = export.resolve() / "tla"
        for question, expected in sorted(json.loads((tla / "expected.json").read_text()).items()):
            with tempfile.TemporaryDirectory() as meta:
                p = subprocess.run(
                    ["java", "-cp", jar, "tlc2.TLC", "-noGenerateSpecTE", "-metadir", meta,
                     "-config", f"{question}.cfg", export.resolve().name],
                    cwd=tla, capture_output=True, text=True)
            got = MEANS.get(p.returncode)
            if got is None:
                print(p.stdout + p.stderr)
            code = 2 if got is None else 0 if got == expected else 1
            worst = max(worst, code)
            print(f"{['agrees', 'DIFFERS', 'NO ANSWER'][code]:9} {export.name} {question}: "
                  f"workflow tool {expected}, TLC {got or p.returncode}")
    sys.exit(worst)


main()
