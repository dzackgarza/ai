import json
import os
from pathlib import Path
import select
import subprocess
import sys


def send(process, message):
    process.stdin.write(json.dumps(message, ensure_ascii=False) + "\n")
    process.stdin.flush()


def receive(process):
    ready, _, _ = select.select([process.stdout], [], [], 120)
    if not ready:
        raise TimeoutError("Antigravity ACP did not answer within 120 seconds")
    line = process.stdout.readline()
    if not line:
        error = process.stderr.read()
        raise RuntimeError(f"Antigravity ACP closed its output: {error}")
    return json.loads(line)


def request(process, message_id, method, params):
    send(
        process,
        {"jsonrpc": "2.0", "id": message_id, "method": method, "params": params},
    )
    while True:
        message = receive(process)
        if message.get("id") == message_id:
            if "error" in message:
                raise RuntimeError(json.dumps(message["error"], ensure_ascii=False))
            return message["result"]
        render_notification(message)


def render_content(content):
    if isinstance(content, list):
        for item in content:
            render_content(item)
    elif isinstance(content, dict):
        if content.get("type") == "text":
            print(content.get("text", ""))
        elif "text" in content:
            print(content["text"])
        else:
            print(json.dumps(content, ensure_ascii=False)[:2000])
    elif content is not None:
        print(str(content))


def render_notification(message):
    if message.get("method") != "session/update":
        return
    update = message["params"]["update"]
    kind = update.get("sessionUpdate")
    if kind == "user_message_chunk":
        print("\n[USER]")
        render_content(update.get("content"))
    elif kind == "agent_message_chunk":
        print("\n[ASSISTANT]")
        render_content(update.get("content"))
    elif kind == "agent_thought_chunk":
        print("\n[THINKING]")
        render_content(update.get("content"))
    elif kind in {"tool_call", "tool_call_update"}:
        print(f"\n[TOOL {kind.upper()}]")
        render_content(update)
    elif kind == "plan":
        print("\n[PLAN]")
        render_content(update.get("entries"))
    else:
        print(f"\n[{str(kind).upper()}]")
        render_content(update)


def parse_agy(identifier):
    session_id = Path(identifier).stem if identifier.endswith(".db") else identifier
    process = subprocess.Popen(
        ["agy", "acp", "--disable-telemetry"],
        stdin=subprocess.PIPE,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=True,
        bufsize=1,
        cwd=os.getcwd(),
    )
    try:
        capabilities = request(
            process,
            0,
            "initialize",
            {
                "protocolVersion": 1,
                "clientInfo": {"name": "reading-transcripts", "version": "1"},
                "clientCapabilities": {
                    "fs": {"readTextFile": False, "writeTextFile": False},
                    "terminal": False,
                },
            },
        )
        if not capabilities.get("agentCapabilities", {}).get("loadSession"):
            raise RuntimeError("Antigravity ACP does not support session loading")
        print(f"=== Antigravity CLI Transcript: {session_id} ===")
        request(
            process,
            1,
            "session/load",
            {"sessionId": session_id, "cwd": os.getcwd(), "mcpServers": []},
        )
    finally:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


if __name__ == "__main__":
    if len(sys.argv) != 2:
        print("Usage: python parse_agy_log.py <conversation-id | conversation.db>")
        sys.exit(1)
    try:
        parse_agy(sys.argv[1])
    except BrokenPipeError:
        sys.exit(0)
