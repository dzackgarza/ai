#!/usr/bin/env python3
"""Print each pin in a tracked pyproject.toml below DIR that has no reason.

A pin is an exact version, an upper bound, requires-python with one of the two,
a rev or tag of a source, exclude-newer, or a direct reference. Its reason is an
entry of the table [tool.pins] in the same file:

    [tool.pins.pytest]
    reason = "pytest 9 raises KeyError in its traceback filter under Python 3.14."
    remove-when = "a pytest release contains the correction"

The key is the name of the package, or requires-python, or exclude-newer. A pin
that fixes a version needs remove-when. A direct reference to a branch or to no
revision needs the reason only. An entry for a name that has no pin is printed
too, because a reason that outlives its pin misleads. The generated definition of
the shared environment repeats the requirements of its members, whose own files
hold the reasons, so a file with tool.production-python.generated-by is not read.

In "NAME @ git+URL@REF", REF is a rev when it is 7 to 40 hexadecimal digits, a
tag when it starts like a version number, and a branch otherwise.
"""

import re
import subprocess
import sys
import tomllib
from pathlib import Path

FIXING = re.compile(r"(===|==|~=|<=|<)\s*[^,;\s]+")
NAME = re.compile(r"^\s*([A-Za-z0-9][A-Za-z0-9._-]*)")


def normal(name):
    return re.sub(r"[-_.]+", "-", name).lower()


def requirement_pin(requirement):
    """(kind, needs a removal condition) for a requirement that is a pin, else None."""
    text = requirement.split(";")[0]
    if " @ " in text or re.match(r"^[A-Za-z0-9._-]+(\[[^]]*\])?@", text):
        reference = text.split("@", 1)[1].strip()
        ref = reference.rsplit("@", 1)[1].split("#")[0] if "@" in reference.split("://", 1)[-1] else ""
        if re.fullmatch(r"[0-9a-f]{7,40}", ref):
            return "rev", True
        if re.match(r"v?\d", ref):
            return "tag", True
        return "direct reference", False
    operators = [match.group(1) for match in FIXING.finditer(text)]
    if any(operator in ("==", "===") for operator in operators):
        return "exact version", True
    if operators:
        return "upper bound", True
    return None


def pins(project):
    """(key in [tool.pins], kind, needs a removal condition, the pin as printed, a pattern that finds its line)."""
    table = project.get("project", {})
    uv = project.get("tool", {}).get("uv", {})
    groups = project.get("dependency-groups", {})
    requirements = [
        *table.get("dependencies", []),
        *(entry for extra in table.get("optional-dependencies", {}).values() for entry in extra),
        *(entry for group in groups.values() for entry in group if isinstance(entry, str)),
        *project.get("build-system", {}).get("requires", []),
        *uv.get("constraint-dependencies", []),
        *uv.get("override-dependencies", []),
    ]
    for requirement in requirements:
        found = requirement_pin(requirement)
        if found:
            literal = re.split(r'["\\]', requirement)[0]
            yield normal(NAME.match(requirement).group(1)), *found, requirement, r"[\"']" + re.escape(literal)
    python = table.get("requires-python", "")
    if FIXING.search(python):
        yield "requires-python", "requires-python", True, python, r"^\s*requires-python\s*="
    if "exclude-newer" in uv:
        yield "exclude-newer", "exclude-newer", True, str(uv["exclude-newer"]), r"^\s*exclude-newer\s*="
    for name, source in uv.get("sources", {}).items():
        for entry in source if isinstance(source, list) else [source]:
            fixed = next((key for key in ("rev", "tag") if key in entry), None)
            if fixed:
                pattern = rf"\b{fixed}\s*=\s*[\"']{re.escape(entry[fixed])}[\"']"
                yield normal(name), fixed, True, f"{name} {entry[fixed]}", pattern
            elif "git" in entry or "url" in entry:
                address = entry.get("git") or entry["url"]
                yield normal(name), "direct reference", False, f"{name} {address}", r"[\"']" + re.escape(address) + r"[\"']"


def line_of(lines, pattern, taken):
    number = next((n for n, line in enumerate(lines) if (n, pattern) not in taken and re.search(pattern, line)), 0)
    taken.add((number, pattern))
    return number + 1


def complaints(file, shown):
    text = file.read_text()
    project = tomllib.loads(text)
    if "generated-by" in project.get("tool", {}).get("production-python", {}):
        return []
    lines = text.splitlines()
    reasons = {normal(key): entry for key, entry in project.get("tool", {}).get("pins", {}).items()}
    found, taken, pinned = [], set(), set()
    for key, kind, removal, pin, pattern in pins(project):
        pinned.add(key)
        entry = reasons.get(key, {})
        number = line_of(lines, pattern, taken)
        if not str(entry.get("reason", "")).strip():
            found.append((number, f"{kind}: {pin}: no reason in [tool.pins.{key}]"))
        elif removal and not str(entry.get("remove-when", "")).strip():
            found.append((number, f"{kind}: {pin}: no removal condition in [tool.pins.{key}]"))
    for key in sorted(set(reasons) - pinned):
        number = line_of(lines, rf"^\s*\[tool\.pins\.[\"']?{re.escape(key)}[\"']?\]|^\s*[\"']?{re.escape(key)}[\"']?\s*=", taken)
        found.append((number, f"[tool.pins.{key}]: no such pin"))
    return [f"{shown}:{number}: {message}" for number, message in sorted(found, key=lambda entry: entry[0])]


def main(directory):
    tracked = subprocess.run(["git", "-C", directory, "ls-files", "-z", "--", "pyproject.toml", "*/pyproject.toml"],
                             check=True, capture_output=True, text=True).stdout
    found = [line for name in sorted(filter(None, tracked.split("\0")))
             for line in complaints(Path(directory, name), name)]
    print("\n".join(found), end="\n" if found else "")
    return 1 if found else 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: pin_check.py DIR")
    sys.exit(main(sys.argv[1]))
