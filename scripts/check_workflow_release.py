#!/usr/bin/env python3
"""Compare the staged Lean workflow sources, and the files generated from them, with the staged release record."""

import hashlib
import json
import subprocess
import sys

WORKFLOWS = "spec-kit/workflows/"
FORMAL = WORKFLOWS + "formal/"
MANIFEST = FORMAL + "manifest.json"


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
    listed = set(git("ls-files", "--", FORMAL, WORKFLOWS + "*.yml", WORKFLOWS + "*.yaml").decode().splitlines())
    manifest = json.loads(git("show", ":" + MANIFEST))
    recorded = {
        **{FORMAL + name: digest for name, digest in manifest["sources"].items()},
        **{WORKFLOWS + name: digest for name, digest in manifest["native"].items()},
        **manifest["installed"],
        **manifest["generated"],
    }
    lean = {path for path in listed if path.startswith(FORMAL) and path.endswith(".lean")} - {FORMAL + "Table.lean"}
    shared = {path for path in listed if "/" not in path.removeprefix(WORKFLOWS)}
    names = lean | shared | recorded.keys()
    changed = set(git("diff", "--cached", "--name-only", "--no-renames").decode().splitlines())
    if not changed & (names | {MANIFEST}):
        return 0
    present = git("ls-files", "--", *sorted(names)).decode().splitlines()
    staged = staged_blobs(present)
    stale = sorted(name for name in names if staged.get(name) != recorded.get(name))
    if not stale:
        return 0
    print(f"{MANIFEST} records other content for {', '.join(stale)}.", file=sys.stderr)
    inputs = lean | {FORMAL + name for name in ("lakefile.toml", "lean-toolchain", "check.sh", "ordered-model.sh")}
    outputs = (names - inputs) | {MANIFEST, WORKFLOWS + "breaches.tsv"} | manifest.get("sections", {}).keys()
    if (sys.argv[1:] == ["--prepare"] and set(stale) <= inputs and not changed & outputs
            and not git("diff", "--name-only") and not git("ls-files", "--others", "--exclude-standard")):
        if subprocess.run(["just", "generate-workflows"]).returncode:
            print("Workflow generation failed. Correct the error before retrying.", file=sys.stderr)
            return 1
        print("Review and stage the generated release with the source and retry the commit.", file=sys.stderr)
    else:
        print("Check for edits to generated files and unstaged inputs before retrying.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
