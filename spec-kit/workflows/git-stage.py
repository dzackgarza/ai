#!/usr/bin/env python3
from __future__ import annotations

import json
import os
import re
import subprocess
import sys
from pathlib import Path

TARGET = "dzackgarza/chat-on-steroids"
RUNS = Path(".specify/workflows/runs")


def git(*args: str, input: str | None = None) -> str:
    return subprocess.check_output(["git", *args], input=input, text=True).strip()


def remote_slug(url: str) -> str:
    match = re.fullmatch(r"(?:https?://(?:[^/@]+@)?github\.com/|ssh://(?:[^/@]+@)?github\.com/|[^/@]+@github\.com:)([\w.-]+/[\w.-]+?)(?:\.git)?/?", url)
    return match[1].lower() if match else ""


def destination() -> str | None:
    remotes = git("remote").splitlines()
    owned = [name for name in remotes if remote_slug(git("remote", "get-url", "--push", name)) == TARGET]
    if owned:
        if len(owned) != 1:
            raise ValueError("Select the one owned push remote.")
        return owned[0]
    if subprocess.run(["git", "config", "--get", "--bool", "speckit.nativeGit"], capture_output=True, text=True).stdout.strip() == "true":
        owned = [name for name in remotes if remote_slug(git("remote", "get-url", "--push", name)).startswith("dzackgarza/")]
        if len(owned) != 1:
            raise ValueError("Native Git requires exactly one owned push remote.")
        return owned[0]
    return None


def active_stage(operation: str) -> tuple[str, str, dict]:
    run = os.environ.get("SPECKIT_GIT_RUN", "")
    step = os.environ.get("SPECKIT_GIT_STEP", "")
    if not re.fullmatch(r"[a-f0-9-]+", run) or not step.startswith(f"git-{operation}-"):
        raise ValueError("Use the current native Spec Kit workflow stage, not raw git or a trivial declaration.")
    state = json.loads((RUNS / run / "state.json").read_text())
    current = state.get("current_step_id", "")
    if state.get("run_id") != run or state.get("workflow_id") not in {"owner-sdd", "writing", "decompose"} or state.get("status") != "running" or step not in current.split(":"):
        raise ValueError(f"Native workflow {run} is not executing {step}; its state is {state.get('status')} at {current}.")
    return run, current, state


def guard_commit() -> None:
    if destination() is None and not os.environ.get("SPECKIT_GIT_RUN"):
        return
    active_stage("commit")
    if git("symbolic-ref", "--short", "HEAD") != "main":
        raise ValueError("Native workflow checkpoints belong on main.")


def guard_push(url: str, refs: Path) -> None:
    if remote_slug(url) != TARGET and destination() is None and not os.environ.get("SPECKIT_GIT_RUN"):
        return
    rows = [line.split() for line in refs.read_text().splitlines() if line]
    if not rows:
        return
    active_stage("push")
    remote = destination()
    if not remote or url != git("remote", "get-url", "--push", remote):
        raise ValueError("The push destination differs from the workflow's owned remote.")
    if len(rows) != 1 or len(rows[0]) != 4:
        raise ValueError("Native publication updates one main ref.")
    _, new, ref, old = rows[0]
    if ref != "refs/heads/main" or new != git("rev-parse", "HEAD") or set(old) == {"0"}:
        raise ValueError("Native publication must advance the existing main ref to the current revision.")
    subprocess.run(["git", "merge-base", "--is-ancestor", old, new], check=True)
    recorded = {
        result.get("output", {}).get("data", {}).get("commit")
        for path in RUNS.glob("*/state.json")
        for name, result in json.loads(path.read_text()).get("step_results", {}).items()
        if any(part.startswith("git-commit-") for part in name.split(":"))
        and result.get("status") == "completed"
        and result.get("output", {}).get("data")
    }
    missing = set(git("rev-list", f"{old}..{new}").splitlines()) - recorded
    if missing:
        raise ValueError(f"No native run has a commit result for outgoing revisions: {', '.join(sorted(missing))}")


def execute(operation: str) -> None:
    remote = destination()
    if remote is None:
        print(json.dumps({"skipped": "repository uses its existing delivery path"}))
        return
    run, step, _ = active_stage(operation)
    os.environ["SPECKIT_GIT_REMOTE_URL"] = git("remote", "get-url", "--push", remote)
    if git("symbolic-ref", "--short", "HEAD") != "main":
        raise ValueError("Use main for native Git operations.")
    if operation == "commit":
        changed = subprocess.run(["git", "diff", "--cached", "--quiet"]).returncode
        message_path = RUNS / run / "commit-message.txt"
        if changed == 0:
            print(json.dumps({"commit": None}))
            return
        if changed != 1:
            raise ValueError("Cannot read the staged changes.")
        message = message_path.read_text().strip()
        if not message:
            raise ValueError("Write the commit message in the native run's commit-message.txt.")
        parent = git("rev-parse", "HEAD")
        tree = git("write-tree")
        message += f"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n"
        subprocess.run(["git", "commit", "-F", "-"], input=message, text=True, stdout=sys.stderr, check=True)
        revision = git("rev-parse", "HEAD")
        if git("show", "-s", "--format=%T", revision) != tree or git("show", "-s", "--format=%P", revision) != parent:
            raise ValueError("The committed tree or parent changed during the operation.")
        message_path.unlink()
        print(json.dumps({"commit": revision, "tree": tree, "parent": parent}))
    else:
        revision = git("rev-parse", "HEAD")
        subprocess.run(["git", "push", remote, "HEAD:refs/heads/main"], stdout=sys.stderr, check=True)
        observed = git("ls-remote", "--refs", remote, "refs/heads/main").split()
        if observed != [revision, "refs/heads/main"]:
            raise ValueError("The published main revision differs from the native candidate.")
        print(json.dumps({"published": revision}))


if __name__ == "__main__":
    try:
        os.chdir(git("rev-parse", "--show-toplevel"))
        operation = sys.argv[1]
        if operation == "guard-commit":
            guard_commit()
        elif operation == "guard-push":
            guard_push(sys.argv[2], Path(sys.argv[3]))
        elif operation in {"commit", "push"}:
            execute(operation)
        else:
            raise ValueError("Unknown native Git operation.")
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        print(f"Spec Kit Git gate refused: {error}", file=sys.stderr)
        print("Read AGENTS.md, 'Workflow-owned Git checkpoints' (chat-on-steroids), "
              "and ~/ai/spec-kit/workflows/README.md#native-git-checkpoints. "
              "Inspect the existing run with speckit-flow next RUN_ID; do not bypass the hook.",
              file=sys.stderr)
        sys.exit(1)
