#!/usr/bin/env python3
"""Measure VM capacity and the stores visible to the current maintenance UID.

An owner continuation uses the original sample identity/time, performs inventory
only, and publishes its own observations. A floor check publishes its new actual
capacity result without changing the original daily measurement time.
"""
from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
from datetime import datetime, timezone
from pathlib import Path

GIB = 1 << 30
SHARED = "openmath-env"
COPIES = ("*/.elan", "*/.cache/sage-image", "*/.lake/packages", "*/.TinyTeX", "*/texlive")


def timestamp() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def report_path() -> Path:
    return Path.home() / "repo/.specify/workflows/disk.json"


def publish(report: dict) -> None:
    repository = Path.home() / "repo"
    path = report_path()
    if subprocess.run(["git", "check-ignore", "-q", str(path)], cwd=repository).returncode:
        common = subprocess.check_output(["git", "rev-parse", "--path-format=absolute", "--git-common-dir"], cwd=repository, text=True).strip()
        with (Path(common) / "info/exclude").open("a") as exclude:
            exclude.write("\n/.specify/workflows/disk.json\n")
    path.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.NamedTemporaryFile(mode="w", dir=path.parent, delete=False) as pending:
        json.dump(report, pending, indent=1)
        pending.write("\n")
    os.replace(pending.name, path)


def observed_store(path: str, size: int, complete: bool = True) -> dict:
    identity = os.stat(path, follow_symlinks=False)
    return {"path": path, "bytes": size, "gib": round(size / GIB, 1),
            "uid": identity.st_uid, "device": identity.st_dev, "inode": identity.st_ino,
            "complete": complete}


def scan(command: list[str], root: Path, unreadable: dict[str, dict]) -> subprocess.CompletedProcess:
    result = subprocess.run(command, capture_output=True, env={**os.environ, "LC_ALL": "C"})
    for message in os.fsdecode(result.stderr).splitlines():
        match = re.match(r"(?:du: cannot (?:read directory|access) |find: )(.+): (.+)", message)
        path = Path(match[1].strip("'\"`")) if match else root
        try:
            uid = path.lstat().st_uid
        except OSError:
            uid = None
        unreadable[str(path)] = {"path": str(path), "uid": uid, "error": message}
    return result


def inventory(least: int, homes: Path, roots: list[Path]) -> tuple[list[dict], list[dict], list[dict]]:
    unreadable: dict[str, dict] = {}
    stores = []
    for root in roots:
        listing = scan(["du", "-0", "-B1", "-d", "4", str(root)], root, unreadable)
        for line in os.fsdecode(listing.stdout).split("\0"):
            if not line:
                continue
            size, path = line.split("\t", 1)
            if int(size) >= least:
                try:
                    stores.append(observed_store(path, int(size), not any(Path(p).is_relative_to(path) for p in unreadable)))
                except OSError as error:
                    unreadable[path] = {"path": path, "uid": None, "error": str(error)}
    patterns = [argument for pattern in COPIES for argument in ("-o", "-path", pattern)][1:]
    found = scan(["find", str(homes), "-mindepth", "2", "-name", SHARED, "-prune", "-o", "-type", "d", "(", *patterns, ")", "-prune", "-print0"], homes, unreadable)
    copies = []
    for path in sorted(filter(None, os.fsdecode(found.stdout).split("\0"))):
        listing = scan(["du", "-0", "-sB1", path], Path(path), unreadable)
        if not listing.stdout:
            continue
        try:
            copies.append(observed_store(path, int(listing.stdout.split(b"\t", 1)[0]), listing.returncode == 0))
        except OSError as error:
            unreadable[path] = {"path": path, "uid": None, "error": str(error)}
    return sorted(stores, key=lambda item: item["path"]), copies, list(unreadable.values())


def measure(least: int, trigger: int) -> dict:
    homes = Path.home().parent
    roots = [homes, homes.with_name("home")]
    work = os.environ.get("WORK_UNIT", "")
    now = timestamp()
    if ":inspect:" in work:
        epoch, continuation = work.split(":inspect:", 1)
        incident, original_time = continuation.split(":", 1)
        datetime.fromisoformat(original_time)  # reject malformed sample identity
        report = {"kind": "inventory", "sample_id": epoch, "incident_id": incident, "time": original_time, "due": "yes"}
        if os.environ.get("RUN_ID") == incident:
            # The original incident may need to refresh a legacy incomplete
            # inventory. Do not replace its only capacity observation with an
            # inventory-only report or silently change its measurement epoch.
            prior = json.loads(report_path().read_text())
            if (prior.get("kind", "capacity") != "capacity" or prior.get("uid") != os.getuid()
                    or prior.get("time") != original_time or prior.get("sample_id", epoch) != epoch
                    or prior.get("incident_id", incident) not in (incident, "")):
                raise SystemExit("Original incident inventory does not match the retained capacity observation")
            report = {**prior, "kind": "capacity", "sample_id": epoch, "incident_id": incident}
    else:
        usage = shutil.disk_usage(Path.home())
        used = round(100 * usage.used / usage.total, 1)
        report = {"kind": "capacity", "sample_id": work or now, "incident_id": os.environ.get("RUN_ID", ""),
                  "time": now, "free_gib": round(usage.free / GIB, 1), "used_gib": round(usage.used / GIB, 1), "used_percent": used}
    stores, listed, unreadable = inventory(least, homes, roots)
    report.update(uid=os.getuid(), home=str(Path.home()), roots=[str(root) for root in roots],
                  inspected_at=timestamp(), unreadable=len(unreadable), unreadable_paths=unreadable,
                  stores=stores, copies=listed)
    if ":inspect:" not in work:
        report["due"] = "yes" if 100 * usage.used > trigger * usage.total or listed or unreadable else "no"
    publish(report)
    return report


def floor(percent: int) -> dict:
    usage = shutil.disk_usage(Path.home())
    used = round(100 * usage.used / usage.total, 1)
    result = {"time": timestamp(), "used_percent": used, "target_percent": percent,
              "free_gib": round(usage.free / GIB, 1), "met": "yes" if 100 * usage.used <= percent * usage.total else "no"}
    path = report_path()
    if path.is_file():
        report = json.loads(path.read_text())
        # Reconcile observations made by this UID without repeating the VM-wide
        # inventory or treating another UID's inaccessible path as removed.
        # The original capacity and inspection timestamps remain unchanged.
        uid = os.getuid()
        if report.get("uid") == uid:
            unreadable = {item["path"]: item for item in report.get("unreadable_paths", [])}
            legacy_unknown = max(0, report.get("unreadable", 0) - len(unreadable))
            updated = {}
            for key in ("stores", "copies"):
                records = []
                for store in report.get(key, []):
                    if store.get("uid") != uid:
                        records.append(store)
                        continue
                    location = store["path"]
                    if location not in updated:
                        try:
                            stat = os.stat(location, follow_symlinks=False)
                        except (FileNotFoundError, NotADirectoryError):
                            updated[location] = None
                        except OSError as error:
                            unreadable[location] = {"path": location, "uid": uid, "error": str(error)}
                            updated[location] = {**store, "complete": False}
                        else:
                            if (store.get("device"), store.get("inode")) == (stat.st_dev, stat.st_ino):
                                updated[location] = store
                            else:
                                listing = scan(["du", "-0", "-sB1", location], Path(location), unreadable)
                                if listing.stdout:
                                    updated[location] = observed_store(location, int(listing.stdout.split(b"\t", 1)[0]), listing.returncode == 0)
                                else:
                                    updated[location] = {**store, "complete": False}
                    if updated[location] is not None:
                        records.append(updated[location])
                report[key] = records
            report["unreadable_paths"] = list(unreadable.values())
            report["unreadable"] = legacy_unknown + len(unreadable)
            report["reconciled_at"] = timestamp()
        report["floor"] = result
        publish(report)
    return result


def main() -> None:
    command, *numbers = sys.argv[1:]
    print(json.dumps({"measure": measure, "floor": floor}[command](*map(int, numbers)), indent=1))


if __name__ == "__main__":
    main()
