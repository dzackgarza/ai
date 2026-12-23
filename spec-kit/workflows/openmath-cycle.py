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

RESEARCH = {"research-plan", "research-task"}
RESEARCH_GATES = {
    ("research-plan", "formalize-statement"),
    ("research-task", "solve-mathematical-task"),
    ("research-task", "execute-task"),
    ("statement-construction", "construct"),
}

MAINTENANCE = "disk-repair"
PULL = "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash"

SETTLED = {"unsettled", "retired_workflow", "exhausted"}

Presence = Literal["none", "idle", "busy", "absent"]
JsonValue = str | int | float | bool | None | list["JsonValue"] | dict[str, "JsonValue"]
Record = dict[str, JsonValue]


def authorized(head: str, subject: str, busy: bool, queued: bool, limited: bool, prior_action: bool) -> bool:
    return flow.decide("authorized", {
        "head": head or "", "subject": subject, "busy": bool(busy), "queued": bool(queued),
        "limited": bool(limited), "priorAction": bool(prior_action),
    })


def can_resume(assigned: bool, own_input: bool, external: bool, unresolved: bool) -> bool:
    return flow.decide("can-resume", {
        "assigned": bool(assigned), "ownInput": bool(own_input),
        "external": bool(external), "unresolved": bool(unresolved),
    })


def matches_epoch(expected: Record, actual: Record) -> bool:
    return flow.decide("matches-epoch", {"expected": expected, "actual": actual})


class Question(TypedDict, total=False):
    id: str
    subject: str
    type: Literal["bool", "enum", "locator", "text"]
    options: list[str]
    ask: str
    when: dict[str, JsonValue]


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


def issue_slug(url: str) -> str:
    return flow.decide("issue-slug", url)


def project(repository: str) -> str:
    return repository.split("/", 1)[1]


def research_holder(lane: Record) -> bool:
    return flow.decide("research-holder", lane)


def admitted_lane(repository: Record, lanes: list[Record]) -> tuple[Record | None, str]:
    lane, error = flow.decide("admitted-lane", {"repository": repository, "lanes": lanes})
    return lane, error


def local_lanes(observed: Record, name: str) -> list[Record]:
    return [lane for lane in observed["lanes"] if lane["repository"] == name]


def render(questions: list[Question]) -> str:
    return flow.decide("render", questions)


def validated_answers(run: Path, prefix: str = "") -> dict[str, Record]:
    checked = subprocess.run(
        [str(flow.FLOW), "orchestrator", "answers", str(run), prefix],
        capture_output=True,
        text=True,
    )
    if checked.returncode:
        raise SystemExit(checked.stderr.strip())
    target = run / f"{prefix}answers.json"
    return read(target) if target.exists() else {}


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


ACHIEVED = ["changed-source", "relevant-check", "exact-obstacle", "status-only", "none"]
OBSTACLES = ["construction", "premise", "review", "tool", "job", "pause", "capacity"]
JOBS = ["pending", "failed", "succeeded"]
CONTINUE = "Follow only the current authorized step and the displayed recovery instruction. Preserve the original assignment and its acceptance checks. Verify the result at its consumer. Advance only with the required evidence or record the precise external obstacle with speckit-flow block."
CONFINED = "Work on the assigned source now using only installed inputs. No fetch, build, export or advance into a check. Leave the complete native checks pending. Preserve actual edits and record the first unmet prerequisite."
DELIVERY = "Complete only the identified native delivery of the already reviewed artifact. Run its required ordinary focused artifact check and normal bounded commit/push checks using installed inputs, publish through the existing repository path and verify the exact published artifact. No new artifact, review, dependency download, build, export or full local suite. If any required operation does not fit or lacks an input, preserve the candidate and record the precise obstacle; do not bypass a check. Stop at the end of this delivery."
RETEST = "Verify the changed prerequisite in the assigned environment, retest only the original blocked operation and use speckit-flow unblock only with successful consumer evidence. Preserve the original run, disk floor, pins and installations. No new pass or direct cleanup."


def steps_of(run: Path) -> Record:
    return read(run / "state.json")["step_results"]


def hold_questions(item: Record, available: int) -> list[Question]:
    run = item["run_id"]
    subject = f"{item['repository']} {item['checkout']} {run} ({item['state']}, step {item['step']}, holder {item['holder']})"
    asked: list[Question] = []

    def ask(
        name: str,
        kind: str,
        text: str,
        options: list[str] | None = None,
        when: dict[str, JsonValue] | None = None,
    ) -> None:
        question: Question = {
            "id": f"{run}:{name}",
            "subject": subject,
            "type": kind,
            "ask": text,
        }
        if options:
            question["options"] = options
        if when:
            question["when"] = when
        asked.append(question)

    ask(
        "return",
        "locator",
        "Give the locator of the holder's latest return: the chat turn or the native run record.",
    )
    ask("achieved", "enum", "What did that return achieve?", ACHIEVED)
    ask(
        "obstacle",
        "enum",
        "What is the exact obstacle?",
        OBSTACLES,
        {"question": f"{run}:achieved", "value": "exact-obstacle"},
    )
    ask("source", "text", "Name the artifact you read and what you observed in it.")
    ask("consumer", "text", "Name the immediate operation that consumes that artifact.")
    ask(
        "next",
        "text",
        "Name the exact source and declaration that the holder works on next, or the correction and the distinction to test.",
    )
    ask(
        "owner",
        "text",
        "Name who must act on the obstacle: the planner, the source authority, the review consumer, the installation owner or the holder.",
        when={
            "question": f"{run}:obstacle",
            "in": [
                "construction",
                "premise",
                "review",
                "tool",
                "job",
                "pause",
                "capacity",
            ],
        },
    )
    ask(
        "writes",
        "text",
        "List the repository paths that the immediate operation writes, separated by commas.",
    )
    ask(
        "fits",
        "bool",
        f"Do the bytes that the immediate operation alone requires fit in the {available} available bytes?",
    )
    ask(
        "required",
        "text",
        "Give the bytes that the immediate operation alone requires, as an integer.",
        when={"question": f"{run}:fits", "value": False},
    )
    if item.get("job"):
        ask(
            "job",
            "enum",
            f"What is the outcome of job {item['job']} in the holder's latest records?",
            JOBS,
        )
    if item["state"] == "blocked":
        ask(
            "available",
            "bool",
            f"Do the current source, native assignment and holder's return confirm all inputs and authority for the holder's own next operation ({item['research_operation']})? Cite them. Answer false for any external dependency, changed assignment or delegated work."
            if item.get("research_operation")
            else "Is the prerequisite that the block names available now, by the evidence of its owner?",
        )
    if item["state"] == "blocked" and item["maintenance"]:
        ask(
            "prepare",
            "locator",
            "Give the absolute path of the shared-environment owner's provider-trash-RUN-preparation.json for this run, or none.",
        )
        ask(
            "proof",
            "locator",
            "Give the absolute path of the shared-environment owner's provider check .stdout for this run.",
            when={"question": f"{run}:available", "value": True},
        )
        ask(
            "observation",
            "text",
            "Quote the successful observation exactly as the provider check prints it.",
            when={"question": f"{run}:available", "value": True},
        )
    if item["prior"] and item["prior"].get("delivery"):
        ask(
            "effect",
            "text",
            "Compare the previous intervention with its consumer: what changed, or did not change, after it?",
        )
    if (
        item["pending"]
        or (item["prior"] or {}).get("wait", {}).get("kind") == "uncertain"
    ):
        ask(
            "resolved_delivery", "bool",
            "Does the provider log conclusively settle the interrupted dispatch and show that no earlier instruction is still pending?",
        )
        ask(
            "reconciliation",
            "text",
            "Reconcile the earlier interrupted or uncertain dispatch from the provider log.",
        )
    return asked


def holds(run: Path) -> None:
    inspection = steps_of(run)["inspect-holds"]["output"]["data"]
    available = inspection["resources"]["disk"]["available_bytes"]
    questions = [
        question
        for item in inspection["holds"]
        for question in hold_questions(item, available)
    ]
    (run / "recover-questions.json").write_text(json.dumps(questions, indent=1))
    print(
        json.dumps(
            {
                "ask": "yes" if questions else "no",
                "asked": len(questions),
                "questionnaire": render(questions) or "- none",
            }
        )
    )


def recovery_body(item: Record, row: Record) -> str:
    """The worker receives only the current scoped operation, never a command archive."""
    return (
        f"# Current action\\n\\n{row['action']}\\n\\n"
        f"Run {item['run_id']} in {item['repository']} {item['checkout']} at step {item['step']}. "
        f"Original assignment: {item['work_unit']}. Source: {row['source']}. "
        f"Consumer: {row['consumer']}. Corrections: {', '.join(row['corrections']) or 'none'}.\\n"
        "Keep the original subject, acceptance criteria and review boundary. No later task.\\n"
    )


def compose(run: Path) -> None:
    steps = steps_of(run)
    inspection = steps["inspect-holds"]["output"]["data"]
    resources = inspection["resources"]
    answers = validated_answers(run, "recover-")
    observed = read(run / "facts.json")
    limited = observed["limited"]
    attachments = run / "attachments"
    attachments.mkdir(exist_ok=True)
    rows: dict[str, JsonValue] = {}
    sent: set[str] = set()
    retest = False
    for item in inspection["holds"]:
        run_id = item["run_id"]

        def answer(name: str, run_id: str = run_id) -> JsonValue:
            return (
                answers[f"{run_id}:{name}"]["value"]
                if f"{run_id}:{name}" in answers
                else None
            )

        achieved, obstacle = answer("achieved"), answer("obstacle")
        cause = (
            "partial"
            if achieved in {"changed-source", "relevant-check"}
            else obstacle
            if achieved == "exact-obstacle"
            else "status"
        )
        writes = sorted(
            {path.strip() for path in str(answer("writes")).split(",") if path.strip()}
        )
        row: Record = {
            "return": str(answer("return")),
            "source": str(answer("source")),
            "consumer": str(answer("consumer")),
            "cause": cause,
            "owner": str(answer("owner") or item["holder"]),
            "corrections": [note["path"] for note in item["corrections"]],
            "writes": writes,
        }
        for name in ("effect", "reconciliation"):
            if answer(name):
                row[name] = str(answer(name))
        evidence = answers[f"{run_id}:return"]["evidence"]

        def wait(
            kind: str,
            operation: str,
            proof: str,
            run_id: str = run_id,
            row: Record = row,
            **extra: JsonValue,
        ) -> None:
            rows[run_id] = {
                **row,
                "wait": {
                    "kind": kind,
                    "operation": operation,
                    "evidence": proof,
                    **extra,
                },
            }

        next_step = str(answer("next"))
        actions = {
            "partial": f"Continue from {row['source']}: work on {next_step} and check it at {row['consumer']}.",
            "status": f"Work on {next_step} now and check it at {row['consumer']}.",
            "premise": f"Correction from {row['owner']}: {row['source']}. Test this distinction in the actual target: {next_step}.",
            "construction": f"Check the authorized construction at {row['consumer']}. Preserve the original scope and do not start a new construction.",
            "review": f"Give the review receipt {row['source']} to its native consumer {row['consumer']}.",
            "job": f"Job {item.get('job')} succeeded: {row['source']}. Recheck {row['consumer']} at its exact pin and record speckit-flow unblock only with its successful evidence.",
        }
        row["action"] = actions.get(
            str(cause),
            f"Route the {cause} obstacle of {row['consumer']} to {row['owner']}.",
        )
        if item.get("research_operation") and cause in {"partial", "status"}:
            row["action"] = (
                f"Continue your assigned work from {row['source']}. Use the existing source and library results for {next_step}. "
                f"Check the full original operation at {row['consumer']}. Keep the same scope and attempt budget. "
                "Only unblock with successful evidence at that operation. A helper alone cannot discharge the block."
            )
        if "verify-enforcement" in item["step"].split(":"):
            row["action"] = (
                f"Independently verify the producer's completed artifact {row['source']} "
                f"at {row['consumer']}. Do not author or repair the producer's work."
            )
        if ((item["pending"] or (item["prior"] or {}).get("wait", {}).get("kind") == "uncertain")
                and answer("resolved_delivery") is not True):
            wait("uncertain", "reconcile provider delivery", str(answer("reconciliation") or evidence))
            continue
        if cause == "pause":
            wait("pause", row["consumer"], evidence)
            continue
        if cause == "job" and answer("job") != "succeeded":
            wait(
                "dependency",
                row["consumer"],
                f"job {item.get('job')} {answer('job')}: {evidence}",
            )
            continue
        preparing = (cause == "tool" and item["maintenance"] and item["state"] == "blocked"
                     and not item["pending"] and answer("prepare") not in {None, "none"})
        if cause == "tool" and not preparing:
            wait("dependency", row["consumer"], f"installation owner {row['owner']}: {evidence}")
            continue
        if item.get("research_operation") and not can_resume(
            bool(item.get("work_unit")) and not item["bind_holder"],
            answer("available") is True,
            cause not in {"partial", "status"},
            bool(item.get("pending")) and answer("resolved_delivery") is not True,
        ):
            wait("dependency", row["consumer"], f"Holder lacks the immediate input or authority ({cause}): "
                 f"{answers[f'{run_id}:available']['evidence']}")
            continue
        if item["state"] == "blocked" and not preparing and not answer("available"):
            wait(
                "dependency",
                row["consumer"],
                f"{row['owner']} has not made the prerequisite available: {answers[f'{run_id}:available']['evidence']}",
            )
            continue
        if answer("fits") is False:
            required = int(str(answer("required")))
            if required <= resources["disk"]["available_bytes"]:
                raise SystemExit(
                    f"{run_id}:required fits the available bytes; answer fits true"
                )
            wait("space", row["consumer"], evidence, required_bytes=required)
            continue
        if limited:
            wait("quota", row["consumer"], "a provider usage meter is at 100 percent")
            continue
        if cause == "capacity":
            raise SystemExit(
                f"{run_id}:obstacle is capacity, but the operation fits and usage and agent capacity remain"
            )
        if item["repository"] in sent:
            wait("dependency", row["consumer"], "the repository already has its ordered operation")
            continue
        if preparing:
            row["action"] = f"Install only the shared-environment owner's managed trash for {run_id}."
        action = row["action"]
        if action == (item["prior"] or {}).get("last_sent"):
            wait(
                "dependency",
                row["consumer"],
                f"unchanged obstacle after the same remedy; escalate to the coordinator: {evidence}",
            )
            continue
        if preparing:
            rows[run_id] = {**row, "send": True, "prepare_file": answer("prepare")}
            sent.add(item["repository"])
            continue
        if item["state"] == "blocked":
            row["resolution"] = str(
                answer("observation") or answers[f"{run_id}:available"]["evidence"]
            )
        if item["maintenance"]:
            if retest:
                wait(
                    "dependency",
                    row["consumer"],
                    "one maintenance retest per cycle across the VM",
                )
                continue
            retest = True
            row["evidence_file"] = str(answer("proof"))
        body = recovery_body(item, row)
        if hashlib.sha256(body.encode()).hexdigest() in item["attempted_attachments"]:
            wait("dependency", row["consumer"], "previous delivery requires reconciliation; no repeated instruction")
            continue
        path = attachments / f"{run_id}.md"
        path.write_text(body)
        rows[run_id] = {
            **row,
            "send": True,
            "action": action,
            "attachment_file": str(path),
        }
        sent.add(item["repository"])
    (run / "returns.json").write_text(json.dumps(rows, indent=1))
    print(
        json.dumps(
            {
                "sends": sum(
                    1
                    for row in rows.values()
                    if isinstance(row, dict) and row.get("send")
                ),
                "rows": len(rows),
            }
        )
    )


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
    if operation == "holds":
        holds(run)
    elif operation == "compose":
        compose(run)
    elif operation == "dispatch":
        dispatch(run)
    else:
        raise SystemExit(f"Unknown operation {operation}")


if __name__ == "__main__":
    main(sys.argv[1:])
