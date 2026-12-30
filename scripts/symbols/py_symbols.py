#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# dependencies = ["jedi"]
# ///
import argparse
from pathlib import Path

import jedi


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Scope-aware references and rename for a Python symbol (Jedi)"
    )
    parser.add_argument("command", choices=["references", "rename"])
    parser.add_argument("file", type=Path)
    parser.add_argument("line", type=int, help="1-based line of the symbol")
    parser.add_argument("column", type=int, help="0-based column inside the symbol")
    parser.add_argument("new_name", nargs="?")
    parser.add_argument("--project", type=Path, default=Path.cwd())
    args = parser.parse_args()

    project = jedi.Project(path=args.project)
    script = jedi.Script(path=args.file, project=project)
    if args.command == "references":
        for name in script.get_references(args.line, args.column):
            print(f"{name.module_path}:{name.line}:{name.column + 1}")
        return
    if not args.new_name:
        parser.error("rename needs new_name")
    refactoring = script.rename(args.line, args.column, new_name=args.new_name)
    for path in sorted(refactoring.get_changed_files()):
        print(path)
    refactoring.apply()


if __name__ == "__main__":
    main()
