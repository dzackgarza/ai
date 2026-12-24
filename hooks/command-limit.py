#!/usr/bin/env python3
import json
import os
import signal
import socket
import subprocess
import sys
import time
from pathlib import Path
from typing import NamedTuple

SCRIPT = Path(__file__).resolve()
RULES = json.loads(SCRIPT.with_suffix(".json").read_text(encoding="utf-8"))
TICKS = os.sysconf("SC_CLK_TCK")
GONE = (FileNotFoundError, ProcessLookupError)


class Process(NamedTuple):
    parent: int
    session: int
    start: float


def is_build(command: list[str]) -> bool:
    return any(command[: len(build)] == build for build in map(str.split, RULES["builds"]))


def strings(pid: int, name: str) -> list[str]:
    try:
        return Path(f"/proc/{pid}/{name}").read_bytes().decode(errors="replace").split("\0")[:-1]
    except (*GONE, PermissionError):
        return []


def processes() -> dict[int, Process]:
    found = {}
    for entry in os.listdir("/proc"):
        if entry.isdigit():
            try:
                stat = Path(f"/proc/{entry}/stat").read_text(errors="replace")
            except GONE:
                continue
            fields = stat.rpartition(")")[2].split()
            if fields[0] != "Z":
                found[int(entry)] = Process(int(fields[1]), int(fields[3]), int(fields[19]) / TICKS)
    return found


def command_sessions(harness: int, running: dict[int, Process]) -> dict[int, list[int]]:
    own = running[harness].session
    parents = {harness, 1} if os.environ.get("CLAUDE_CODE_REMOTE") == "true" else {harness}
    marker = f"CLAUDE_PID={harness}"
    sessions = {}
    for pid, process in running.items():
        leader = running.get(process.session)
        if process.session not in {own, os.getsid(0)} and (leader is None or leader.parent in parents):
            sessions.setdefault(process.session, []).append(pid)
    return {
        session: pids for session, pids in sessions.items() if any(marker in strings(pid, "environ") for pid in pids)
    }


def allowed_seconds(pids: list[int]) -> int:
    for pid in pids:
        command = strings(pid, "cmdline")
        if command[1:3] == [str(SCRIPT), "build"] and is_build(command[3:]):
            return RULES["build_seconds"]
    return RULES["seconds"]


def send(pids: list[int], number: signal.Signals) -> None:
    for pid in pids:
        try:
            os.kill(pid, number)
        except ProcessLookupError:
            pass


def tell(pids: list[int], seconds: int) -> None:
    message = RULES["limit_reached"].format(seconds=seconds, script=SCRIPT)
    try:
        with open(f"/proc/{min(pids)}/fd/2", "a", encoding="utf-8") as output:
            output.write(f"\n{message}\n")
    except GONE:
        pass


def watch(harness: int) -> None:
    ended = set()
    while harness in (running := processes()):
        now = time.clock_gettime(time.CLOCK_BOOTTIME)
        sessions = command_sessions(harness, running)
        ended &= sessions.keys()
        for session, pids in sessions.items():
            seconds = allowed_seconds(pids)
            if session in ended:
                send(pids, signal.SIGKILL)
            elif now - min(running[pid].start for pid in pids) >= seconds:
                tell(pids, seconds)
                send(pids, signal.SIGTERM)
                ended.add(session)
        time.sleep(1)


def start(harness: int) -> None:
    lock = socket.socket(socket.AF_UNIX)
    try:
        lock.bind(f"\0command-limit-{harness}")
    except OSError:
        return
    if os.fork():
        return
    os.setsid()
    null = os.open(os.devnull, os.O_RDWR)
    for descriptor in (0, 1, 2):
        os.dup2(null, descriptor)
    watch(harness)


def build(command: list[str]) -> int:
    if not is_build(command):
        raise SystemExit(RULES["not_a_build"].format(builds=", ".join(RULES["builds"]), seconds=RULES["seconds"]))
    return subprocess.run(command).returncode


if sys.argv[1:2] == ["build"]:
    raise SystemExit(build(sys.argv[2:]))
start(int(os.environ["CLAUDE_PID"]))
