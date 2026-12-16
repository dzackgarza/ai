#!/usr/bin/env python3
"""Measure the disk of a worker for the disk-repair workflow.

    disk.py measure BYTES PERCENT
                            each directory of BYTES or more, to depth 4, below
                            the directory of the project homes (the parent of
                            HOME) and below the shared home `home` beside it;
                            the report also lists in `copies` each copy of the
                            research environment in a project home outside the
                            shared instance `openmath-env`, and `due` is yes
                            when the disk is more than PERCENT used or a copy
                            exists; the report goes to
                            ~/repo/.specify/workflows/disk.json
    disk.py floor PERCENT   whether the filesystem of HOME is at most PERCENT used
    disk.py empty DIRECTORY empty a disk-repair run's trash directory, which must
                            lie below ~/.local/share/disk-repair-trash, with
                            trash-empty and report the bytes it freed; trashing
                            into the home trash frees no space on its filesystem
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from datetime import datetime, timezone
from pathlib import Path

GIB = 1 << 30
SHARED = "openmath-env"
COPIES = ("*/.elan", "*/.cache/sage-image", "*/.lake/packages", "*/.TinyTeX", "*/texlive")


def publish(report: dict) -> None:
    repository = Path.home() / "repo"
    path = repository / ".specify/workflows/disk.json"
    if subprocess.run(["git", "check-ignore", "-q", str(path)], cwd=repository).returncode:
        common = subprocess.check_output(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=repository, text=True).strip()
        with (Path(common) / "info/exclude").open("a") as exclude:
            exclude.write("\n/.specify/workflows/disk.json\n")
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(report, indent=1) + "\n")


def copies(homes: Path) -> list[dict]:
    patterns = [argument for pattern in COPIES for argument in ("-o", "-path", pattern)][1:]
    found = subprocess.run(
        ["find", str(homes), "-mindepth", "2", "-name", SHARED, "-prune", "-o", "-type", "d", "(", *patterns, ")", "-prune", "-print"],
        capture_output=True, text=True,
    ).stdout.split()
    listed = []
    for path in sorted(found):
        size = int(subprocess.run(["du", "-sB1", path], capture_output=True, text=True).stdout.split()[0])
        listed.append({"path": path, "bytes": size, "gib": round(size / GIB, 1), "uid": os.stat(path).st_uid})
    return listed


def measure(least: int, trigger: int) -> dict:
    homes = Path.home().parent
    roots = [homes, homes.with_name("home")]
    stores = []
    unreadable = 0
    for root in roots:
        if not os.access(root, os.R_OK | os.X_OK):
            sys.exit(f"{root} cannot be listed, so its stores cannot be measured.")
        listing = subprocess.run(["du", "-B1", "-d", "4", str(root)], capture_output=True, text=True)
        unreadable += len(listing.stderr.splitlines())
        for line in listing.stdout.splitlines():
            size, path = line.split("\t", 1)
            if int(size) >= least:
                stores.append({"path": path, "bytes": int(size), "gib": round(int(size) / GIB, 1), "uid": os.stat(path).st_uid})
    usage = shutil.disk_usage(Path.home())
    used = round(100 * usage.used / usage.total, 1)
    listed = copies(homes)
    report = {
        "time": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "uid": os.getuid(),
        "roots": [str(root) for root in roots],
        "free_gib": round(usage.free / GIB, 1),
        "used_gib": round(usage.used / GIB, 1),
        "used_percent": used,
        "unreadable": unreadable,
        "stores": sorted(stores, key=lambda store: store["path"]),
        "copies": listed,
        "due": "yes" if used > trigger or listed else "no",
    }
    publish(report)
    return report


def floor(percent: int) -> dict:
    usage = shutil.disk_usage(Path.home())
    used = round(100 * usage.used / usage.total, 1)
    return {"used_percent": used, "target_percent": percent, "free_gib": round(usage.free / GIB, 1), "met": "yes" if used <= percent else "no"}


def size(path: Path) -> int:
    listing = subprocess.run(["du", "-sB1", str(path)], capture_output=True, text=True, check=True)
    return int(listing.stdout.split()[0])


def empty(directory: str) -> dict:
    root = Path.home() / ".local/share/disk-repair-trash"
    path = Path(directory)
    if path.is_symlink() or path.parent != root or root.is_symlink():
        sys.exit(f"{path} is not a run trash directory directly below {root}.")
    if not path.exists():
        return {"path": str(path), "emptied_bytes": 0}
    if not shutil.which("trash-empty"):
        sys.exit(f"trash-empty is not installed for uid {os.getuid()}; the trashed files remain in {path}.")
    before = size(path)
    subprocess.run(["trash-empty", "--trash-dir", str(path), "-f"], check=True)
    return {"path": str(path), "emptied_bytes": before - size(path)}


def main() -> None:
    command, *arguments = sys.argv[1:]
    if command == "empty":
        report = empty(*arguments)
    else:
        report = {"measure": measure, "floor": floor}[command](*map(int, arguments))
    print(json.dumps(report, indent=1))


if __name__ == "__main__":
    main()
