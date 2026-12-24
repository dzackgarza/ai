#!/usr/bin/env python3
"""Compare the staged Lean workflow sources with the staged release record."""

import hashlib
import json
import subprocess
import sys

FORMAL = "spec-kit/workflows/formal/"
MANIFEST = FORMAL + "manifest.json"
ROUTE = "Run just generate-workflows, then stage its changes with the source."


def git(*command: str) -> bytes:
    return subprocess.run(["git", *command], check=True, capture_output=True).stdout


def staged_blobs(paths: list[str]) -> dict[str, str]:
    request = "".join(f":{path}\n" for path in paths).encode()
    out = subprocess.run(
        ["git", "cat-file", "--batch"], input=request, check=True, capture_output=True
    ).stdout
    found, offset = {}, 0
    for path in paths:
        end = out.index(b"\n", offset)
        size = int(out[offset:end].split()[2])
        found[path] = hashlib.sha256(out[end + 1 : end + 1 + size]).hexdigest()
        offset = end + size + 2
    return found


def main() -> int:
    if not git("diff", "--cached", "--name-only", "--", FORMAL).strip():
        return 0
    listed = git("ls-files", "--", FORMAL).decode().splitlines()
    recorded = json.loads(git("show", ":" + MANIFEST))["sources"]
    lean = {path.removeprefix(FORMAL) for path in listed if path.endswith(".lean")} - {"Table.lean"}
    names = sorted(lean | recorded.keys())
    present = [name for name in names if FORMAL + name in listed]
    staged = staged_blobs([FORMAL + name for name in present])
    stale = [name for name in names if staged.get(FORMAL + name) != recorded.get(name)]
    if stale:
        print(f"{MANIFEST} records other content for {', '.join(stale)}. {ROUTE}", file=sys.stderr)
    return int(bool(stale))


if __name__ == "__main__":
    sys.exit(main())
