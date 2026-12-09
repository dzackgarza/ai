#!/usr/bin/env python3
"""Measure the disk of a worker for the disk-repair workflow.

    disk.py measure BYTES   each directory of BYTES or more below the parent of
                            HOME (the homes of all projects), to depth 4
    disk.py floor BYTES     whether the filesystem of HOME has BYTES free
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

GIB = 1 << 30


def measure(least: int) -> dict:
    root = Path.home().parent
    listing = subprocess.run(["du", "-x", "-B1", "-d", "4", str(root)], capture_output=True, text=True)
    stores = []
    for line in listing.stdout.splitlines():
        size, path = line.split("\t", 1)
        if int(size) >= least:
            stores.append({"path": path, "bytes": int(size), "gib": round(int(size) / GIB, 1), "uid": os.stat(path).st_uid})
    usage = shutil.disk_usage(root)
    return {
        "uid": os.getuid(),
        "root": str(root),
        "free_gib": round(usage.free / GIB, 1),
        "used_gib": round(usage.used / GIB, 1),
        "unreadable": len(listing.stderr.splitlines()),
        "stores": sorted(stores, key=lambda store: store["path"]),
    }


def floor(least: int) -> dict:
    free = shutil.disk_usage(Path.home()).free
    return {"free_bytes": free, "floor_bytes": least, "met": "yes" if free >= least else "no"}


def main() -> None:
    command, least = sys.argv[1], int(sys.argv[2])
    print(json.dumps({"measure": measure, "floor": floor}[command](least), indent=1))


if __name__ == "__main__":
    main()
