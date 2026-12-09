#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# ///
import argparse
import re
import subprocess
import sys

SMAPS_FIELDS = ("Pss", "Swap")


def process_table() -> dict[int, tuple[int, str]]:
    out = subprocess.run(
        ["ps", "-eo", "pid=,ppid=,args="], capture_output=True, text=True, check=True
    ).stdout
    table = {}
    for line in out.splitlines():
        pid, ppid, args = line.split(None, 2)
        table[int(pid)] = (int(ppid), args)
    return table


def descendants(table: dict[int, tuple[int, str]], root: int) -> list[int]:
    found = [root]
    for pid in found:
        found.extend(c for c, (p, _) in table.items() if p == pid and c not in found)
    return found


def pss_swap_kb(pid: int) -> int:
    try:
        text = open(f"/proc/{pid}/smaps_rollup").read()
    except OSError:
        return 0
    return sum(
        int(m.group(1))
        for field in SMAPS_FIELDS
        for m in [re.search(rf"^{field}:\s+(\d+) kB", text, re.M)]
        if m
    )


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Sum PSS+Swap and count processes in the trees whose command line matches PATTERN"
    )
    parser.add_argument("pattern")
    args = parser.parse_args()
    table = process_table()
    roots = [
        pid
        for pid, (ppid, cmd) in table.items()
        if re.search(args.pattern, cmd)
        and pid != subprocess.os.getpid()
        and not (ppid in table and re.search(args.pattern, table[ppid][1]))
    ]
    pids = sorted({d for r in roots for d in descendants(table, r)})
    total = sum(pss_swap_kb(p) for p in pids)
    print(f"pattern={args.pattern} processes={len(pids)} pss_plus_swap_mb={total / 1024:.1f}")
    sys.exit(0 if pids else 1)


if __name__ == "__main__":
    main()
