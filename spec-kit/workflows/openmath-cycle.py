#!/usr/bin/env python3
import hashlib
import json
import os
import shlex
import subprocess
import sys
import tempfile
from pathlib import Path, PurePosixPath
from typing import Literal, TypedDict

sys.path.insert(0, str(Path(__file__).resolve().parent))
import flow

PULL = "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash"

Presence = Literal["none", "idle", "busy", "absent"]
JsonValue = str | int | float | bool | None | list["JsonValue"] | dict[str, "JsonValue"]
Record = dict[str, JsonValue]


def matches_epoch(expected: Record, actual: Record) -> bool:
    return flow.decide("matches-epoch", {"expected": expected, "actual": actual})


class Need(TypedDict, total=False):
    key: str
    repository: str
    checkout: str
    run_id: str | None
    work_unit: str
    holder: str | None
    step: str
    reconciliation: str
    pending: Record
    state: str
    kind: str
    chat: str
    pick: Literal["holder", "idle", "chosen"]
    exclude: list[str]
    line: str
    model: str
    command: str
    work: str
    wait: Record
    claim: Record
    attempt: int
    updated: str | None
    writes: list[str]
    capacity: bool
    order: int
    research_operation: str
    ref: Record
    sessions: list[str]


def read(path: Path) -> JsonValue:
    return json.loads(path.read_text())


def project(repository: str) -> str:
    return repository.split("/", 1)[1]


def confirmed_receipt(need: Need, status: str, output: str) -> Record | None:
    return flow.decide(
        "confirmed-receipt", {"need": need, "status": status, "output": output}
    )


def confirm_effect(run: Path, key: str) -> Need:
    confirmed = subprocess.run(
        [str(flow.FLOW), "orchestrator", "confirm-effect", str(run), key],
        capture_output=True,
        text=True,
    )
    if confirmed.returncode:
        raise ValueError(confirmed.stderr.strip())
    return json.loads(confirmed.stdout)


CONTINUE = "Follow only the current authorized step and the displayed recovery instruction. Preserve the original assignment and its acceptance checks. Verify the result at its consumer. Advance only with the required evidence or record the precise external obstacle with speckit-flow block."
RETEST = "Verify the changed prerequisite in the assigned environment, retest only the original blocked operation and use speckit-flow unblock only with successful consumer evidence. Preserve the original run, disk floor, pins and installations. No new pass or direct cleanup."


def steps_of(run: Path) -> Record:
    return read(run / "state.json")["step_results"]


CYCLE_ISSUES = "dzackgarza/ai"


def routed_failure(item: Record, wait: Record) -> Record:
    """File a dispatch failure that repeats the previous cycle's, so it ends routed rather than retried unseen."""
    prior = (item.get("prior") or {}).get("wait") or {}
    if (
        wait["kind"] != "uncertain"
        or prior.get("kind") != "uncertain"
        or prior.get("operation") != wait["operation"]
    ):
        return wait
    lines = [line for line in str(wait["evidence"]).splitlines() if line.strip()]
    cause = lines[-1].strip() if lines else wait["operation"]
    digest = hashlib.sha256(f"{wait['operation']}\n{cause}".encode()).hexdigest()[:12]
    found = subprocess.run(
        [
            "gh",
            "api",
            "-X",
            "GET",
            "search/issues",
            "-f",
            f"q=repo:{CYCLE_ISSUES} is:issue is:open in:title {digest}",
            "--jq",
            ".items[0].html_url // empty",
        ],
        check=False,
        capture_output=True,
        text=True,
        timeout=45,
    )
    url = found.stdout.strip() if found.returncode == 0 else ""
    if found.returncode != 0:
        return {**wait, "routing_error": found.stderr.strip() or "cause search unavailable"}
    if not url:
        title = f"OpenMath cycle: {wait['operation']} fails in two consecutive cycles ({digest})"
        body = (
            f"The OpenMath cycle could not deliver the recovery action of run {item['run_id']} "
            f"({item['repository']}, checkout {item['checkout']}, step {item['step']}) in two consecutive cycles. "
            f"Operation: {wait['operation']}.\n\nLast evidence:\n\n```\n{str(wait['evidence'])[-3000:]}\n```\n\n"
            "Every cycle retries the dispatch; this issue is the routed cause until the operation succeeds."
        )
        created = subprocess.run(
            [
                "gh",
                "api",
                f"repos/{CYCLE_ISSUES}/issues",
                "-f",
                f"title={title}",
                "-f",
                f"body={body}",
                "--jq",
                ".html_url",
            ],
            check=False,
            capture_output=True,
            text=True,
            timeout=45,
        )
        url = created.stdout.strip() if created.returncode == 0 else ""
    return {**wait, "filed": url} if url else {**wait, "routing_error": "no confirmed issue URL"}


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


def recovery_matches(need: Need, item: Record, approved: Record, chat: str) -> bool:
    run_id = item["run_id"]
    row = approved["rows"][run_id]
    return (
        need.get("kind") == "recover"
        and need.get("run_id") == run_id
        and need["repository"] == item["repository"]
        and need["checkout"] == item["checkout"]
        and matches_epoch({**need, "holder": need["chat"]}, item)
        and need["chat"] == item["holder"]
        and need["ref"] == approved["target_refs"][run_id]
        and chat == f"{project(need['repository'])}/{need['chat']}"
        and matches_epoch(item, {**row, "run_id": run_id})
        and not row.get("wait")
    )


def deliver_recovery(run: Path, item: Record, approved: Record, chat: str, seen: set[str]) -> Record:
    run_id = item["run_id"]
    row = approved["rows"][run_id]
    need = confirm_effect(run, run_id)
    if not recovery_matches(need, item, approved, chat):
        raise ValueError("the approved recovery no longer matches the ordered holder")
    name = project(item["repository"])
    if run_id in approved["preparations"]:
        line = approved["preparations"][run_id]["command"]
        readback = None
    else:
        checkout = PurePosixPath(item["checkout"])
        sibling = checkout.parts[:1] == ("..",)
        remote = (
            staged_recovery(item["checkout"], run_id, row["attachment"])
            if sibling
            else str(checkout / ".specify/workflows/runs" / run_id / "recovery.md")
        )
        if (PurePosixPath(remote).is_absolute() or ".." in PurePosixPath(remote).parts
                or hashlib.sha256(Path(row["attachment_file"]).read_bytes()).hexdigest() != row["attachment"]):
            raise ValueError("recovery upload does not match the approved path or content")
        upload = subprocess.run(
            ["openmath-status", "files", "put", name, row["attachment_file"], remote, "--replace"],
            check=False, capture_output=True, text=True, timeout=90,
        )
        if upload.returncode != 0:
            return {"wait": {
                "kind": "uncertain", "operation": "recovery.md upload",
                "evidence": upload.stderr.strip() or f"files put exited {upload.returncode}",
            }}
        with tempfile.TemporaryDirectory() as scratch:
            copy = Path(scratch) / "recovery.md"
            subprocess.run(
                ["openmath-status", "files", "get", name, remote, "--output", str(copy)],
                check=True, capture_output=True, text=True, timeout=90,
            )
            readback = hashlib.sha256(copy.read_bytes()).hexdigest()
        if readback != row["attachment"]:
            return {"wait": {
                "kind": "uncertain", "operation": "recovery.md readback",
                "evidence": f"readback {readback} differs from {row['attachment']}",
            }}
        final = RETEST if item["maintenance"] else CONTINUE
        bind = f" {shlex.join(['--holder', item['holder']])}" if item["bind_holder"] else ""
        receive = ""
        if sibling:
            arguments = shlex.join([
                "receive-recovery", item["checkout"], run_id,
                "" if item["bind_holder"] else item["holder"], readback,
            ])
            receive = f"~/ai/spec-kit/workflows/openmath-cycle.py {arguments} && "
        run_arg = shlex.quote(run_id)
        path = f".specify/workflows/runs/{run_id}/recovery.md"
        verify = shlex.join(["printf", "%s\\n", f"{readback}  {path}"]) + " | sha256sum -c -"
        line = (f"{PULL} && cd ~/repo/{shlex.quote(item['checkout'])} && {receive}{verify} "
                f"&& cat {shlex.quote(path)} && speckit-flow next {run_arg}{bind} "
                f"&& printf '%s\\n' {shlex.quote(final)}")
        if confirm_effect(run, run_id) != need:
            raise ValueError("the recovery target changed during transfer")
    result = subprocess.run(
        ["openmath-status", "say", "--if-idle", "--json", chat, line],
        check=False, capture_output=True, text=True, timeout=90,
    )
    if result.returncode == 3:
        return {"wait": {"kind": "writer", "operation": "send", "evidence": f"{chat} became busy before delivery"}}
    receipt = confirmed_receipt(need, str(result.returncode), result.stdout)
    if not receipt or receipt["message_id"].strip() in seen:
        return {"wait": {
            "kind": "uncertain", "operation": "send",
            "evidence": result.stderr.strip() or f"no fresh, confirmed delivery to {chat} (exit {result.returncode})",
        }}
    if readback:
        receipt["attachment_sha256"] = readback
    return receipt


def dispatch(run: Path) -> None:
    steps = steps_of(run)
    approved = steps["check-dispatch"]["output"]["data"]
    inspection = steps["inspect-holds"]["output"]["data"]
    holds_ = {item["run_id"]: item for item in inspection["holds"]}
    seen = set(inspection["receipts"])
    path = run / "receipts.json"
    receipts = read(path) if path.exists() else {}

    def save() -> None:
        pending = path.with_suffix(".tmp")
        pending.write_text(json.dumps(receipts, indent=1))
        pending.replace(path)

    for run_id, chat in approved["targets"].items():
        if run_id in receipts:
            if "message_id" in receipts[run_id]:
                seen.add(receipts[run_id]["message_id"].strip())
            continue
        receipts[run_id] = {"wait": {"kind": "uncertain", "operation": "dispatch",
                                      "evidence": "interrupted transfer; reconcile the provider log"}}
        save()
        try:
            result = deliver_recovery(run, holds_[run_id], approved, chat, seen)
        except (ValueError, TypeError, KeyError, OSError, subprocess.SubprocessError) as error:
            result = {"wait": {"kind": "uncertain", "operation": "recovery preflight or transport",
                               "evidence": str(error) or type(error).__name__}}
        if "message_id" in result:
            seen.add(result["message_id"].strip())
        receipts[run_id] = result
        save()
    for run_id, receipt in receipts.items():
        if "wait" in receipt:
            try:
                receipt["wait"] = routed_failure(holds_[run_id], receipt["wait"])
            except (OSError, subprocess.SubprocessError) as error:
                receipt["wait"]["routing_error"] = str(error)
    save()
    delivered = any("message_id" in receipt for receipt in receipts.values())
    print(json.dumps({"decision": "intervened" if delivered else "waiting", "targets": len(approved["targets"])}))


def main(argv: list[str]) -> None:
    operation = argv[0]
    if operation == "receive-recovery":
        receive_recovery(*argv[1:])
        return
    run = Path(argv[1])
    if operation == "dispatch":
        dispatch(run)
    else:
        raise SystemExit(f"Unknown operation {operation}")


if __name__ == "__main__":
    main(sys.argv[1:])
