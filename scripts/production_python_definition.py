#!/usr/bin/env python3
"""Print the definition of the shared host environment.

The members file names one member for each line: PATH, or PATH after
OWNER/REPO#N[,OWNER/REPO#N] for a member that is installed and not yet
selected. PATH is relative to ~/.local/share/production-python/sources, which
production-python --sources writes. With --list the program prints what the
other scripts read about each member, as JSON.
"""

import json
import sys
import tomllib
from pathlib import Path

REPO = Path(__file__).resolve().parents[1]
GENERATED = '\n[tool.production-python]\ngenerated-by = "scripts/production_python_definition.py"\ngenerated-from = "production-python/members"\n'


def read_members(file):
    """(path, selected) for each line that names a member."""
    found = []
    for line in file.read_text().splitlines():
        words = line.split()
        if not words or words[0].startswith("#"):
            continue
        found.append((words[0], len(words) == 1 or words[1].startswith("#")))
    return found


def group_requirements(groups, name, seen=()):
    found = []
    for entry in groups.get(name, []):
        if isinstance(entry, str):
            found.append(entry)
        elif entry.get("include-group") not in seen:
            found += group_requirements(groups, entry["include-group"], (*seen, name))
    return found


def describe(checkouts, path, selected):
    checkout = checkouts / path
    file = checkout / "pyproject.toml"
    if not file.is_file():
        sys.exit(f"{path}: no pyproject.toml")
    project = tomllib.loads(file.read_text())
    table = project["project"]
    groups = project.get("dependency-groups", {})
    return {
        "path": path,
        "checkout": str(checkout),
        "name": table["name"],
        "selected": selected,
        "package": project.get("tool", {}).get("uv", {}).get("package", "build-system" in project),
        "extras": sorted(table.get("optional-dependencies", {})),
        "groups": sorted({requirement for group in groups for requirement in group_requirements(groups, group)}),
        "scripts": sorted(table.get("scripts", {})),
    }


def array(values):
    return "[\n" + "".join(f"    {json.dumps(value)},\n" for value in values) + "]"


def definition(members):
    members = sorted(members, key=lambda member: member["name"])
    named = [member["name"] + (f"[{','.join(member['extras'])}]" if member["extras"] else "") for member in members]
    development = sorted({requirement for member in members for requirement in member["groups"]})
    sources = [
        f"{member['name']} = {{ path = {json.dumps(member['checkout'])}, "
        + ("editable = true" if member["package"] else "package = false") + " }"
        for member in members
    ]
    return (
        '[project]\nname = "production-python"\nversion = "0"\nrequires-python = ">=3.14"\n'
        + f"dependencies = {array(named)}\n\n[dependency-groups]\ndev = {array(development)}\n\n"
        + f"[tool.uv]\npackage = false\noverride-dependencies = {array(named)}\n\n"
        + "[tool.uv.sources]\n" + "\n".join(sources) + "\n"
        + GENERATED
    )


def main(arguments):
    listing = "--list" in arguments
    files = [argument for argument in arguments if argument != "--list"]
    file = Path(files[0]) if files else REPO / "production-python/members"
    checkouts = Path.home() / ".local/share/production-python/sources"
    members = [describe(checkouts, path, selected) for path, selected in read_members(file)]
    sys.stdout.write(json.dumps(members, indent=1) + "\n" if listing else definition(members))


if __name__ == "__main__":
    main(sys.argv[1:])
