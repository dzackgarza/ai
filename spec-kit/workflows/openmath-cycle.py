#!/usr/bin/env python3
import hashlib
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path


def read(path: Path):
    return json.loads(path.read_text())


def staged_recovery(checkout: str, run_id: str, digest: str) -> str:
    key = hashlib.sha256(json.dumps([checkout, run_id, digest]).encode()).hexdigest()
    return f".specify/workflows/recovery-{key}.md"


def receive_recovery(checkout: str, run_id: str, holder: str, digest: str) -> None:
    root = (Path.home() / "repo").resolve()
    here = Path.cwd()
    worktrees = subprocess.check_output(
        ["git", "worktree", "list", "--porcelain", "-z"], cwd=root, text=True
    ).split("\0")
    if os.path.relpath(here, root) != checkout or f"worktree {here}" not in worktrees:
        raise SystemExit("Recovery requires the assigned Git worktree")
    if run_id in {"", ".", ".."} or Path(run_id).name != run_id:
        raise SystemExit("Invalid recovery run")
    directory = here / ".specify/workflows/runs" / run_id
    state = directory / "state.json"
    if state.resolve() != state or read(state)["run_id"] != run_id:
        raise SystemExit("Recovery requires the assigned native run")
    if holder and (directory / "holder").read_text().strip() != holder:
        raise SystemExit("The recovery holder changed")
    source = root / staged_recovery(checkout, run_id, digest)
    if source.resolve() != source:
        raise SystemExit("Recovery cannot follow a link to its attachment")
    body = source.read_bytes()
    if hashlib.sha256(body).hexdigest() != digest:
        raise SystemExit("Recovery attachment changed after readback")
    with tempfile.TemporaryDirectory(dir=directory) as scratch:
        copy = Path(scratch) / "recovery.md"
        copy.write_bytes(body)
        copy.replace(directory / "recovery.md")
    source.unlink()


def main(argv: list[str]) -> None:
    if argv[0] != "receive-recovery":
        raise SystemExit(f"Unknown operation {argv[0]}")
    receive_recovery(*argv[1:])


if __name__ == "__main__":
    main(sys.argv[1:])
