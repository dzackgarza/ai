#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.12"
# ///
import argparse
import json
import os
import subprocess
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from measure_mcp_processes import descendants, pss_swap_kb, process_table


def tree_mb(root: int) -> tuple[int, float]:
    pids = descendants(process_table(), root)
    return len(pids), sum(pss_swap_kb(p) for p in pids) / 1024


def send(proc, message: dict) -> None:
    proc.stdin.write(json.dumps(message) + "\n")
    proc.stdin.flush()


def receive(proc, request_id: int) -> dict:
    while True:
        line = proc.stdout.readline()
        if not line:
            raise RuntimeError("server closed stdout")
        message = json.loads(line)
        if message.get("id") == request_id:
            return message


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--tool", required=True)
    parser.add_argument("--arguments", default="{}")
    parser.add_argument("--settle", type=float, default=5.0)
    parser.add_argument("command", nargs=argparse.REMAINDER)
    args = parser.parse_args()
    proc = subprocess.Popen(
        args.command[1:] if args.command[:1] == ["--"] else args.command,
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        text=True,
    )
    send(proc, {"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "measure", "version": "0"}}})
    receive(proc, 1)
    send(proc, {"jsonrpc": "2.0", "method": "notifications/initialized"})
    send(proc, {"jsonrpc": "2.0", "id": 2, "method": "tools/list"})
    receive(proc, 2)
    time.sleep(args.settle)
    idle = tree_mb(proc.pid)
    started = time.time()
    send(proc, {"jsonrpc": "2.0", "id": 3, "method": "tools/call", "params": {"name": args.tool, "arguments": json.loads(args.arguments)}})
    result = receive(proc, 3)
    elapsed = time.time() - started
    task = tree_mb(proc.pid)
    print(json.dumps({"idle": {"processes": idle[0], "pss_swap_mb": round(idle[1], 1)}, "task": {"processes": task[0], "pss_swap_mb": round(task[1], 1), "call_seconds": round(elapsed, 2), "is_error": result.get("result", {}).get("isError", "error" in result)}}))
    proc.terminate()
    proc.wait(timeout=20)


if __name__ == "__main__":
    main()
