#!/usr/bin/env python3
import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
from datetime import UTC, datetime, timedelta
from pathlib import Path, PurePosixPath
from typing import Literal, TypedDict

FRESH = timedelta(hours=24)
RESEARCH = {"research-plan", "research-task"}
RESEARCH_GATES = {
    ("research-plan", "formalize-statement"),
    ("research-task", "solve-mathematical-task"),
    ("research-task", "execute-task"),
    ("statement-construction", "construct"),
}


def authorized(head: str, subject: str, busy: bool, queued: bool, limited: bool, prior_action: bool) -> bool:
    return bool(head) and subject == head and not busy and not queued and not limited and not prior_action


def delivery(eligible: bool, success: bool, exact_holder: bool, delivered: bool, message: bool) -> bool:
    return eligible and success and exact_holder and delivered and message


def can_resume(assigned: bool, own_input: bool, external: bool, unresolved: bool) -> bool:
    return assigned and own_input and not external and not unresolved




def matches_epoch(expected: dict, actual: dict) -> bool:
    if not isinstance(expected, dict) or not isinstance(actual, dict):
        return False
    for key, nullable in (
        ("repository", False),
        ("checkout", False),
        ("run_id", False),
        ("work_unit", False),
        ("step", False),
        ("updated", False),
        ("holder", True),
    ):
        if key not in expected or key not in actual:
            return False
        v = expected[key]
        if not (nullable and v is None) and not (isinstance(v, str) and v.strip()):
            return False
        if v != actual[key]:
            return False
    return True


MAINTENANCE = "disk-repair"
PULL = "git -C ~/ai pull -q --ff-only && ~/ai/scripts/install-managed-trash"

REMEDIATION = ["none", "diagnosis-completed", "repair-verified"]
SETTLED = {"unsettled", "retired_workflow", "exhausted"}

Presence = Literal["none", "idle", "busy", "absent"]
JsonValue = str | int | float | bool | None | list["JsonValue"] | dict[str, "JsonValue"]
Record = dict[str, JsonValue]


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
    parts = url.rstrip("/").split("/")
    return f"{parts[-4]}/{parts[-3]}#{parts[-1]}"


def project(repository: str) -> str:
    return repository.split("/", 1)[1]


def lane_key(lane: Record) -> str:
    return (
        str(lane["run_id"])
        if lane.get("run_id")
        else "refused:" + str(lane["work_unit"])
    )


def facts(run: Path) -> Record:
    fleet = read(run / "openmath-lanes.json")
    plan = read(run / "allocations.json")
    meter = read(run / "meter.json")
    agents = [row["chat"] for row in read(run / "agents.json")]
    limited = not meter["rows"] or any(row["pct_used"] >= 100 for row in meter["rows"])
    capacity = "full" if limited else "free"
    lanes = []
    repositories = {}
    for repository, record in fleet.items():
        chats = {chat["chat"]: chat for chat in record["chats"]}
        allocation = plan.get(repository, {})
        repositories[repository] = {
            "allocation": allocation.get("state"),
            "issue": allocation.get("issue"),
            "reason": allocation.get("reason", ""),
            "head": allocation.get("head") or {},
            "action": allocation.get("action") or {},
            "repair": allocation.get("repair"),
            "refused": allocation.get("refused"),
            "held": bool(allocation.get("held_by")),
            "started": "started" in allocation,
            "indexed": record["lanes"] is not None,
            "chats": [
                {"chat": chat["chat"], "state": chat["state"], "queued": chat["queued"], "ref": chat.get("ref")}
                for chat in record["chats"]
            ],
            "busy": any(chat["state"] == "busy" for chat in record["chats"]),
        }
        for checkout, entries in (record["lanes"] or {}).items():
            for entry in entries:
                holder = entry.get("holder")
                chat = chats.get(holder) if holder else None
                presence = (
                    "none"
                    if not holder
                    else "absent"
                    if chat is None
                    else chat["state"]
                )
                updated = entry.get("updated")
                lanes.append(
                    {
                        "key": "",
                        "repository": repository,
                        "checkout": checkout,
                        "run_id": entry.get("run_id"),
                        "workflow": entry["workflow"],
                        "state": entry["state"],
                        "step": entry.get("step"),
                        "work_unit": entry.get("work_unit"),
                        "feature": entry.get("feature"),
                        "tasks": entry.get("tasks") or "",
                        "parent_run_id": entry.get("parent_run_id") or repositories[repository]["head"].get(
                            "parents", {}
                        ).get(entry.get("run_id")),
                        "holder": holder,
                        "presence": presence,
                        "queued": chat["queued"] if chat else [],
                        "request": entry.get("request"),
                        "block": entry.get("block", ""),
                        "updated": updated,
                    }
                )
    # Run identifiers index attachments and recoveries across all projects.
    # An ambiguous identity must not alias a target in a different checkout.
    keys = [lane_key(lane) for lane in lanes]
    for index, (lane, key) in enumerate(zip(lanes, keys)):
        if keys.count(key) > 1:
            lane["key"] = f"ambiguous:{index}:{key}"
            repositories[lane["repository"]]["conflict"] = f"duplicate lane identity {key}"
        else:
            lane["key"] = key
    return {
        "capacity": capacity,
        "limited": limited,
        "agents": agents,
        "lanes": lanes,
        "repositories": repositories,
    }


def research_holder(lane: Record) -> bool:
    return (
        lane["state"] == "blocked"
        and lane["presence"] == "idle"
        and bool(lane["run_id"] and lane["holder"])
        and not re.search(r"\bjob (j[a-z0-9]+)\b", lane.get("block") or "")
        and (lane["workflow"], lane["step"]) in RESEARCH_GATES
    )


def lane_questions(lane: Record, repository: Record) -> list[Question]:
    key, state, presence, workflow = (
        lane["key"],
        lane["state"],
        lane["presence"],
        lane["workflow"],
    )
    subject = f"{lane['repository']} {lane['checkout']} {key} ({workflow}, {state}, step {lane['step']})"
    asked: list[Question] = []

    def ask(
        name: str,
        kind: str,
        text: str,
        options: list[str] | None = None,
        when: dict[str, JsonValue] | None = None,
    ) -> None:
        question: Question = {
            "id": f"{key}:{name}",
            "subject": subject,
            "type": kind,
            "ask": text,
        }
        if options:
            question["options"] = options
        if when:
            question["when"] = when
        asked.append(question)

    def reviewer() -> None:
        author = lane.get("author") if workflow == "review" else lane.get("holder")
        idle = [
            chat["chat"]
            for chat in repository["chats"]
            if chat["state"] == "idle" and author and chat["chat"] != author
        ]
        ask(
            "reviewer",
            "enum",
            "Which listed idle chat of the project uses the reviewer model that the repository's standing rules name? Answer new when none does.",
            idle + ["new"],
        )
        ask(
            "model",
            "text",
            "Give the reviewer model that the repository's standing rules name.",
            when={"question": f"{key}:reviewer", "value": "new"},
        )

    if workflow == MAINTENANCE and state != "blocked":
        return asked
    if presence == "busy" or state == "review_running":
        return asked
    if state == "blocked":
        ask(
            "pause",
            "bool",
            "Does the block record the owner's instruction to pause this run?",
        )
        ask(
            "resolved",
            "bool",
            "Is the prerequisite that the block names available now?",
            when={"question": f"{key}:pause", "value": False},
        )
        ask(
            "owner",
            "enum",
            "Who must act? Choose assigned-researcher only if the missing result is the holder's own assigned work. Cite the assignment and the source showing an in-scope operation can proceed now. Missing authority, another owner's construction, publication, review, tool or job requires its actual owner."
            if research_holder(lane) else "Who must act to make the prerequisite available?",
            list(ROUTES) + (["assigned-researcher"] if research_holder(lane) else []),
            when={"question": f"{key}:resolved", "value": False},
        )
        ask(
            "operation",
            "text",
            "Name the exact operation that makes the prerequisite available.",
            when={"question": f"{key}:resolved", "value": False},
        )
        return asked
    if state in {"review_pending", "review_failed"}:
        reviewer()
        return asked
    if state in {"paused", "review_issued", "stalled"} and presence != "idle":
        if workflow == "review":
            reviewer()
        elif presence == "absent":
            ask(
                "current",
                "bool",
                "Is this run still the current work of its task, not superseded, retired or abandoned by its owning issue or tasks.md?",
            )
    return asked


def admitted_lane(repository: Record, lanes: list[Record]) -> tuple[Record | None, str]:
    """Resolve the allocation to exactly one native operation, never to an idle peer.

    The allocator establishes task order. A run can delegate only along a
    single explicit chain. Missing parents, forks, cycles and stale subjects
    are reconciliation obligations, not a choice among the visible leaves.
    """
    state, head = repository["allocation"], repository.get("head") or {}
    if repository.get("conflict"):
        return None, repository["conflict"]
    if state not in {"ready", "not_ready"} or repository.get("repair"):
        return None, ""
    issue = repository.get("issue")
    if head and head.get("issue") != issue:
        return None, "the allocated issue changed"
    if state == "ready" and not (issue and head):
        return None, "missing ordered allocation"
    if repository["started"]:
        return None, "a reserved start requires reconciliation against the actual receipt and lane"
    ids = head.get("run_ids") or []
    if ids:
        candidates = {lane["run_id"]: lane for lane in lanes if lane["run_id"] in ids}
        if len(candidates) != len(ids) or not all(ids):
            return None, "an assigned run is missing or ambiguous"
        children = {}
        for lane in candidates.values():
            parent = lane.get("parent_run_id") or ""
            if parent in children or (parent and parent not in candidates):
                return None, "conflicting assignments or a missing parent at the current task"
            children[parent] = lane
        current = children.get("")
        if not current:
            return None, "cyclic delegation"
        count = 1
        while True:
            feature, task = head.get("feature"), head.get("task")
            if (current.get("feature") and current["feature"] != feature
                    or current.get("tasks") and current["tasks"] != task
                    or not current.get("work_unit")):
                return None, "the native assignment differs from the ordered task"
            child = children.get(current["run_id"])
            if not child:
                break
            if child["workflow"] == "review":
                child = {**child, "author": current.get("holder")}
            current = child
            count += 1
        if count != len(ids):
            return None, "disconnected delegation"
        return current, ""
    refused = repository.get("refused")
    if refused:
        candidates = [lane for lane in lanes if not lane["run_id"]
                      and lane["checkout"] == refused["checkout"]
                      and lane["work_unit"] == refused["work_unit"]
                      and lane["updated"] == refused["updated"]]
        if len(candidates) != 1:
            return None, "the refused start changed"
        return candidates[0], ""
    if state == "ready":
        action = repository["action"]
        if (not action or action["kind"] == "hand"
                or (action.get("task") or "") != (head.get("task") or "")
                or (action.get("artifact") or "") != (head.get("artifact") or "")):
            return None, "the start does not match the first open task"
    elif repository["held"]:
        return None, "the held assignment lacks an ordered run"
    elif issue:
        identity = issue_slug(issue) + ":not-ready-allocation-remediation"
        candidates = [lane for lane in lanes if lane.get("work_unit") == identity
                      or str(lane.get("work_unit")).startswith(identity + ":")]
        if len(candidates) > 1:
            return None, "multiple allocation repairs are active"
        if candidates:
            return candidates[0], ""
    return None, ""


def local_lanes(observed: Record, name: str) -> list[Record]:
    return [lane for lane in observed["lanes"] if lane["repository"] == name]


def active_questions(observed: Record) -> list[Question]:
    questions = []
    for name, repository in observed["repositories"].items():
        lanes = local_lanes(observed, name)
        active, error = admitted_lane(repository, lanes)
        if (error or repository["busy"] or any(chat["queued"] for chat in repository["chats"])
                or name in observed.get("pending_receipts", {})):
            continue
        if active:
            questions += lane_questions(active, repository)
            # Ask about an existing producer only if the head requests it.
            for owner in ROUTES:
                identity = f"prerequisite:{owner}:{active['work_unit']}"
                for lane in lanes:
                    if lane.get("work_unit") != identity or lane["workflow"] != "systemic-investigation":
                        continue
                    for question in lane_questions(lane, repository):
                        if "when" not in question and active["state"] == "blocked":
                            question["when"] = {"question": active["key"] + ":owner", "value": owner}
                        questions.append(question)
        elif not repository.get("repair"):
            questions += repository_questions(name, repository, lanes)
            if not repository.get("issue"):
                for lane in lanes:
                    if lane["workflow"] == MAINTENANCE:
                        questions += lane_questions(lane, repository)
    return questions


def repository_questions(
    name: str, repository: Record, lanes: list[Record]
) -> list[Question]:
    if (
        repository["allocation"] != "not_ready"
        or repository["held"]
        or not repository["issue"]
    ):
        return []
    issue = issue_slug(repository["issue"])
    if any(
        lane["repository"] == name
        and lane["work_unit"] == f"{issue}:not-ready-allocation-remediation"
        for lane in lanes
    ):
        return []
    subject = f"{name} allocation not_ready for {issue}: {repository['reason']}"
    return [
        {
            "id": f"{name}:remediation",
            "subject": subject,
            "type": "enum",
            "options": REMEDIATION,
            "ask": f"What did the last completed run of {issue}:not-ready-allocation-remediation deliver? Answer none when no such run completed.",
        },
        {
            "id": f"{name}:remediation-run",
            "subject": subject,
            "type": "locator",
            "ask": "Give the run ID of that completed remediation run.",
            "when": {"question": f"{name}:remediation", "value": "repair-verified"},
        },
        {
            "id": f"{name}:remediation-owner",
            "subject": subject,
            "type": "text",
            "ask": "Name the retained owner that the run's diagnosis.json records.",
            "when": {"question": f"{name}:remediation", "value": "diagnosis-completed"},
        },
    ]


def render(questions: list[Question]) -> str:
    groups: dict[str, int] = {}
    for question in questions:
        name = question["subject"].split()[0]
        groups[name] = groups.get(name, 0) + 1
    if len(groups) > 1:
        return "\n".join(f"- {name}: {count} questions" for name, count in groups.items())
    rows = []
    for question in questions:
        options = (
            f" One of: {', '.join(question['options'])}."
            if question.get("options")
            else ""
        )
        when = question.get("when")
        only = f" Answer only when {condition(when)}." if when else ""
        rows.append(
            f"- `{question['id']}` ({question['type']}) {question['subject']}: {question['ask']}{options}{only}"
        )
    return "\n".join(rows)


def maintenance_facts(fleet: Record, lanes: list[Record]) -> Record:
    now = datetime.now(UTC)
    repairs = [lane for lane in lanes if lane["workflow"] == MAINTENANCE]
    times = [
        datetime.fromisoformat(record["disk"]["time"])
        for record in fleet.values()
        if record.get("disk")
    ]
    measured = bool(times) and now - max(times) < FRESH
    active = [
        lane
        for lane in repairs
        if lane["state"]
        in {"running", "review_pending", "review_running", "review_issued"}
        or lane["presence"] == "busy"
    ]
    ready = [
        lane
        for lane in repairs
        if lane["state"] == "paused"
        and not lane["block"]
        and lane["presence"] == "idle"
        and not lane["queued"]
    ]
    candidates = []
    if not measured and not repairs:
        held = {lane["holder"] for lane in lanes if lane["holder"]}
        roster = {
            name: {
                **record,
                "chats": [
                    chat
                    for chat in record["chats"]
                    if chat["state"] == "idle"
                    and not chat["queued"]
                    and chat["chat"] not in held
                ],
            }
            for name, record in fleet.items()
        }
        with tempfile.NamedTemporaryFile("w", suffix=".json") as handle:
            json.dump(roster, handle)
            handle.flush()
            printed = subprocess.check_output(
                [str(Path.home() / "ai/scripts/openmath-disk-due"), handle.name],
                text=True,
            )
        for line in printed.splitlines():
            parts = shlex.split(line)
            candidates.append({"target": parts[4], "line": parts[5]})
    return {
        "measured": measured,
        "repairs": len(repairs),
        "candidates": candidates,
        "resume": ready[0]["key"] if len(ready) == 1 and not active else None,
    }


def maintenance_questions(maintenance: Record) -> list[Question]:
    targets = [candidate["target"] for candidate in maintenance["candidates"]]
    if len(targets) < 2:
        return []
    return [
        {
            "id": "maintenance:pass",
            "subject": f"daily disk pass, candidates {', '.join(targets)}",
            "type": "enum",
            "options": targets,
            "ask": "Which candidate's project owns, by its uid, the largest remaining disposable store in the newest disk measurement? Answer the first candidate when the VM is not under disk pressure.",
        }
    ]


def recurring_obstacles(run: Path) -> dict[str, Record]:
    """Carry unresolved obligations to their next decision, scoped by original occurrence."""
    records = sorted((p for p in run.parent.glob("*/continuations.json") if p.parent != run),
                     key=lambda p: p.stat().st_mtime_ns, reverse=True)
    if len(records) < 2:
        return {}
    latest, previous = [read(p) for p in records[:2]]
    repeated = {}
    for key, row in latest.items():
        prior = previous.get(key)
        if not prior or not all(row.get(k) == prior.get(k) for k in
                                ("repository", "run_id", "work_unit", "step", "updated", "outcome", "action")):
            continue
        detail = row["evidence"]
        kind = (detail.get("wait") or detail).get("kind")
        if (row["outcome"] in {"obstacle", "unresolved"}
                or (row["outcome"] == "paused" and kind in {"uncertain", "no_chat", "dependency", "space"})):
            repeated[key] = {k: row.get(k) for k in ("repository", "run_id", "work_unit", "step", "updated")}
    return repeated


def collect(run: Path) -> None:
    observed = facts(run)
    observed["pending_receipts"] = pending_receipts(run)
    observed["recurring"] = recurring_obstacles(run)
    observed["maintenance"] = maintenance_facts(
        read(run / "openmath-lanes.json"), observed["lanes"]
    )
    questions = active_questions(observed)
    questions += maintenance_questions(observed["maintenance"])
    (run / "facts.json").write_text(json.dumps(observed, indent=1))
    (run / "questions.json").write_text(json.dumps(questions, indent=1))
    print(
        json.dumps(
            {
                "ask": "yes" if questions else "no",
                "asked": len(questions),
                "capacity": observed["capacity"],
                "questionnaire": render(questions),
            }
        )
    )


def applies(question: Question, answers: dict[str, Record]) -> bool:
    when = question.get("when")
    if not when:
        return True
    prior = answers.get(str(when["question"]))
    if prior is None:
        return False
    return (
        prior.get("value") in when["in"]
        if "in" in when
        else prior.get("value") == when["value"]
    )


def condition(when: dict[str, JsonValue]) -> str:
    wanted = (
        f"one of {json.dumps(when['in'])}"
        if "in" in when
        else json.dumps(when["value"])
    )
    return f"{when['question']} is {wanted}"


def validate(questions: list[Question], answers: dict[str, Record]) -> list[str]:
    known = {question["id"] for question in questions}
    errors = [
        f"{name} answers no question of this cycle"
        for name in answers
        if name not in known
    ]
    for question in questions:
        answer = answers.get(question["id"])
        if not applies(question, answers):
            if answer is not None:
                errors.append(
                    f"{question['id']} applies only when {condition(question['when'])}"
                )
            continue
        if not isinstance(answer, dict) or set(answer) != {"value", "evidence"}:
            errors.append(f"{question['id']} needs an object with value and evidence")
            continue
        value, evidence = answer["value"], answer["evidence"]
        if not isinstance(evidence, str) or not evidence.strip():
            errors.append(f"{question['id']} needs an evidence locator")
        kind = question["type"]
        if kind == "bool" and not isinstance(value, bool):
            errors.append(f"{question['id']} needs true or false")
        if kind == "enum" and value not in question["options"]:
            errors.append(f"{question['id']} needs one of {question['options']}")
        if kind in {"locator", "text"} and (
            not isinstance(value, str) or not value.strip()
        ):
            errors.append(f"{question['id']} needs a nonempty {kind}")
    return errors


def validated_answers(run: Path, prefix: str = "") -> dict[str, Record]:
    questions = read(run / f"{prefix}questions.json")
    target = run / f"{prefix}answers.json"
    parts = target.with_suffix(".d")
    answers: dict[str, Record] = {}
    paths = [target] if target.exists() else []
    if parts.is_dir():
        paths = sorted(parts.glob("*.json"))
    for path in paths:
        batch = read(path)
        if not isinstance(batch, dict):
            raise SystemExit(f"{path.name} needs an object keyed by question ID")
        overlap = answers.keys() & batch.keys()
        if overlap:
            raise SystemExit(f"{path.name} repeats answers for {sorted(overlap)}")
        answers.update(batch)
    errors = validate(questions, answers)
    if errors:
        raise SystemExit("\n".join(errors))
    if parts.is_dir():
        target.write_text(json.dumps(answers, indent=1))
    return answers


def check_answers(run: Path) -> None:
    print(json.dumps({"answered": len(validated_answers(run))}))


def value(answers: dict[str, Record], key: str, name: str) -> JsonValue:
    return answers[f"{key}:{name}"]["value"]


def evidence(answers: dict[str, Record], key: str, name: str) -> str:
    return str(answers[f"{key}:{name}"]["evidence"])


def worker(checkout: str, *command: str) -> str:
    return f"{PULL} && cd ~/repo/{shlex.quote(checkout)} && {shlex.join(command)}"


ROUTES = {
    "environment": "the disk-repair owner or the owner of the shared worker environment",
    "planning": "the planning authority of the task",
    "installation": "the installation owner of the tool",
    "source-authority": "the source authority of the task",
    "review-consumer": "the original consumer of the review receipt",
    "upstream": "the owner's fork of the upstream project, or the owner's repository that absorbs the change",
}


def receipt_file(run: Path, key: str) -> Path:
    return run / "receipts" / (key.replace("/", "_").replace(":", "_") + ".json")


def valid_ref(ref: Record | None, session: str) -> bool:
    return (isinstance(ref, dict) and ref.get("session") == session
            and all(isinstance(ref.get(key), str) and ref[key].strip()
                    for key in ("team", "project", "session")))


def confirmed_receipt(need: Need, status: str, output: str) -> Record | None:
    """Process exit or planned service alone cannot establish delivery."""
    try:
        receipt = json.loads(output)
    except (ValueError, TypeError):
        return None
    if not isinstance(receipt, dict):
        return None
    ref, message = receipt.get("chat"), receipt.get("message_id")
    exact = (isinstance(ref, dict) and ref == need.get("ref")
             and all(isinstance(ref.get(k), str) and ref[k].strip()
                     for k in ("team", "project", "session")))
    if need.get("kind") == "new":
        # The provider allocates the session identifier in the same operation.
        # The team and project are known in advance; an existing session cannot
        # supply a receipt for this activation.
        expected = need.get("ref") or {}
        exact = (isinstance(ref, dict)
                 and all(isinstance(ref.get(k), str) and ref[k].strip()
                         for k in ("team", "project", "session"))
                 and all(ref[k] == expected.get(k) for k in ("team", "project"))
                 and ref["session"] not in (need.get("sessions") or []))
    if delivery(need.get("kind") in {"send", "recover", "start", "new"},
                status == "0", exact, receipt.get("outcome") == "delivered",
                isinstance(message, str) and bool(message.strip())):
        return receipt
    return None


def read_receipt(run: Path, key: str, decision: Need) -> Record | None:
    base = str(receipt_file(run, key))
    try:
        return confirmed_receipt(decision, Path(base + ".exit").read_text().strip(),
                                 Path(base + ".out").read_text())
    except (OSError, UnicodeError):
        return None


def reconciled(pending: Record, result: Record) -> bool:
    """A host note cannot settle a different operation or an unknown delivery."""
    confirmation = result.get("provider_result")
    if (result.get("outcome") != "done" or not str(result.get("evidence", "")).strip()
            or not isinstance(confirmation, dict)
            or any(pending[k] != confirmation.get(k)
                   for k in ("cycle", "key", "repository", "command_sha256"))):
        return False
    message = confirmation.get("message_id")
    if pending.get("message_id") and pending["message_id"] != message:
        return False
    return confirmed_receipt(pending, "0", json.dumps(confirmation)) is not None


def confirmed_log(ticket: Record, result: Record, rows: list[Record]) -> bool:
    """Bind an observed provider delivery to the exact prior request."""
    if not reconciled(ticket, result):
        return False
    message = result["provider_result"]["message_id"]
    relevant = [row for row in rows if row.get("id") == message]
    users = [row for row in relevant if row.get("kind") == "user"]
    delivered = [row for row in relevant if row.get("kind") == "delivered"]
    if len(users) != 1 or len(delivered) != 1 or users[0]["seq"] >= delivered[0]["seq"]:
        return False
    digest = hashlib.sha256(users[0]["text"].encode()).hexdigest()
    if ticket.get("payload_sha256"):
        return ticket["payload_sha256"] == digest
    return ticket.get("message_id") == message


def verify_provider_result(ticket: Record, result: Record) -> bool:
    """Use the provider's own status and delivery log, not a copied claim."""
    if not reconciled(ticket, result):
        return False
    ref = result["provider_result"]["chat"]
    target = f"{project(ticket['repository'])}/{ref['session']}"
    try:
        fleet = json.loads(subprocess.check_output(
            ["openmath-status", "status", "--json"], text=True, timeout=60))
        if sum(row["ref"] == ref and (row.get("repository") or {}).get("repository") == ticket["repository"]
               for row in fleet) != 1:
            return False
        message = result["provider_result"]["message_id"]
        with tempfile.TemporaryFile(mode="w+") as output:
            subprocess.run(["openmath-status", "log", target, "--all", "--json"],
                           stdout=output, text=True, timeout=120, check=True)
            output.seek(0)
            rows = [r for line in output if (r := json.loads(line)).get("id") == message]
        return confirmed_log(ticket, result, rows)
    except (OSError, ValueError, TypeError, KeyError, AttributeError, subprocess.SubprocessError):
        return False


def pending_receipts(run: Path) -> dict[str, Record]:
    """Keep unconfirmed commands fenced until the exact subject is resolved."""
    pending = {}
    results = {}
    history = sorted(run.parent.glob("*/plan.json"), key=lambda p: p.stat().st_mtime_ns, reverse=True)
    for path in history:
        if path.parent == run:
            continue
        try:
            plan = read(path)
            checked = path.parent / "verified-deliveries.json"
            work = read(checked) if checked.is_file() else {}
        except (OSError, ValueError):
            continue
        for key, decision in plan.get("decisions", {}).items():
            name = decision.get("repository")
            if not name or name in pending:
                continue
            if decision.get("pending"):
                ticket = decision["pending"]
                results.setdefault((ticket["cycle"], ticket["key"]), work.get(key) or {})
                continue
            if not decision.get("command") or decision.get("kind") not in {"start", "new", "send"}:
                continue
            base = receipt_file(path.parent, key)
            status = Path(str(base) + ".exit")
            if status.is_file() and status.read_text(errors="replace").strip() == "3":
                continue
            if "ref" not in decision:
                # Pre-migration plans cannot prove a delivery or be converted
                # into tickets after the fact. Current queues, busy sessions,
                # native obligations and pending recoveries remain authoritative.
                continue
            if read_receipt(path.parent, key, decision):
                continue
            try:
                message = read(Path(str(base) + ".out")).get("message_id")
            except (OSError, ValueError, AttributeError):
                message = None
            ticket = {k: decision.get(k) for k in ("repository", "kind", "work_unit", "chat", "ref", "sessions")}
            line = (decision.get("line") or "").replace("@CHAT@", decision.get("chat") or "")
            payload = Path(str(base) + ".payload")
            if payload.is_file():
                line = payload.read_text()
            ticket.update(cycle=path.parent.name, key=key, message_id=message,
                          payload_sha256=hashlib.sha256(line.encode()).hexdigest() if line else None,
                          command_sha256=hashlib.sha256(decision["command"].encode()).hexdigest())
            if not reconciled(ticket, results.get((path.parent.name, key), {})):
                pending[name] = ticket
    return pending


def attempts_before(run: Path) -> dict[str, list[Record]]:
    history = sorted(
        (path for path in run.parent.glob("*/plan.json") if path.parent != run),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    attempts: dict[str, list[Record]] = {}
    for path in history:
        try:
            decisions = read(path)["decisions"]
        except (OSError, ValueError, KeyError, TypeError):
            continue
        for key, decision in decisions.items():
            if decision.get("attempt") and read_receipt(path.parent, key, decision):
                attempts.setdefault(key, []).insert(
                    0,
                    {"cycle": path.parent.name, "chat": decision.get("chat")},
                )
    return attempts


def lane_need(
    lane: Record,
    answers: dict[str, Record],
    repository: Record,
    cycle: str,
    maintenance_free: bool,
) -> Need:
    key, state, presence, workflow = (
        lane["key"],
        lane["state"],
        lane["presence"],
        lane["workflow"],
    )
    run, checkout, holder = lane["run_id"], lane["checkout"], lane["holder"]
    need: Need = {
        "key": key,
        "repository": lane["repository"],
        "checkout": checkout,
        "run_id": run,
        "state": state,
        "updated": lane["updated"],
        "work_unit": lane["work_unit"],
        "holder": holder,
        "step": lane["step"],
    }

    def route(owner: str, operation: str, subject: str, reading: str) -> Need:
        scope = lane["work_unit"]
        # An investigation has exactly one escalation, to the existing host
        # authority. A different owner does not reset this recursion bound.
        ancestor = scope if str(scope).startswith("prerequisite:") else ""
        return {
            **need,
            "kind": "wait",
            "claim": {
                "identity": ancestor or f"prerequisite:{owner}:{scope}",
                "recursive": bool(ancestor),
                "owner": owner,
                "operation": operation,
                "subject": subject,
                "reading": reading,
            },
        }

    def blocked_route() -> Need:
        subject = (
            f"blocked run {run} in {lane['repository']} {checkout}"
            if run
            else f"refused start {lane['work_unit']} in {lane['repository']}"
        )
        return route(
            str(value(answers, key, "owner")),
            str(value(answers, key, "operation")),
            subject,
            evidence(answers, key, "owner"),
        )

    def wait(kind: str, detail: str) -> Need:
        return {**need, "kind": "wait", "wait": {"kind": kind, "evidence": detail}}

    def send(
        pick: str, line: str, chat: str = "", exclude: tuple[str, ...] = ()
    ) -> Need:
        return {
            **need,
            "kind": "send",
            "pick": pick,
            "chat": chat or (holder if pick == "holder" else ""),
            "line": line,
            "exclude": list(exclude),
        }

    def resume(chat: str = "@CHAT@") -> str:
        return worker(checkout, "speckit-flow", "next", run, "--holder", chat)

    def planning(operation: str) -> Need:
        return route(
            "planning",
            operation,
            f"{state} run {run} ({workflow}) in {lane['repository']} {checkout}",
            "captured lane state",
        )

    def retest() -> Need:
        told = (
            "The prerequisite that the block names is available: "
            + evidence(answers, key, "resolved")
            + ". Recheck the original blocked operation. Record speckit-flow unblock "
            + run
            + " only with its successful evidence."
        )
        line = resume() + " && printf '%s\\n' " + shlex.quote(told)
        return send("holder" if presence == "idle" else "idle", line)

    def review_session() -> Need:
        # The provider assigns a session ID only after creation. No native
        # command can run until the next observation binds this independent
        # reviewer to the still-current request by that exact session ID.
        return {
            **need, "kind": "new", "model": str(value(answers, key, "model")),
            "line": "Establish this independent reviewer session only. Do not begin review, run commands, "
                    "edit files or act on any task. Await the exact native assignment.",
        }

    def review_start() -> Need:
        chosen = value(answers, key, "reviewer")
        directory = lane["request"]
        line = worker(
            checkout,
            "speckit-flow",
            "start",
            "--workflow",
            "review",
            "--holder",
            "@CHAT@",
            "--request",
            directory,
            f"review:{directory}",
        )
        if chosen == "new":
            return review_session()
        if not holder or chosen == holder:
            return reconciliation(need, "the independent reviewer must differ from the original producer")
        return send("chosen", line, str(chosen), exclude=(holder,))

    if workflow == "review" and (not lane.get("author") or holder == lane.get("author")):
        return reconciliation(need, "bind a distinct reviewer and preserve the original author")
    if workflow == MAINTENANCE:
        if state in SETTLED | {"failed"}:
            subject = f"Maintenance run {run} (disk-repair) in {lane['repository']}, checkout {checkout}, state {state} at step {lane['step']}"
            return route(
                "environment",
                "The environment owner retires it or names its successor; the daily disk pass does not resume it.",
                subject,
                "captured lane state",
            )
        if state == "blocked" and presence != "busy":
            if value(answers, key, "pause"):
                return wait("owner_pause", evidence(answers, key, "pause"))
            if not value(answers, key, "resolved"):
                return blocked_route()
            if run and presence == "idle" and maintenance_free:
                return {**need, "kind": "recover", "pick": "holder", "chat": holder}
            if run and maintenance_free:
                return retest()
        return wait(
            "maintenance",
            f"disk-repair {state} at {lane['step']} is owned by the maintenance owner",
        )
    if state == "review_running":
        return reconciliation(need, f"the original review of {lane.get('request')} has no uniquely bound child")
    if presence == "busy":
        return wait("active_writer", f"holder {holder} is busy")
    if state == "stuck":
        return {
            **need,
            "kind": "recover",
            "pick": "holder" if presence == "idle" else "idle",
            "chat": holder if presence == "idle" else "",
        }
    if state == "blocked":
        if not run:
            if value(answers, key, "pause"):
                return wait("owner_pause", evidence(answers, key, "pause"))
            if value(answers, key, "resolved"):
                return wait(
                    "allocation",
                    f"the refused start's prerequisite is available ({evidence(answers, key, 'resolved')}); the allocator starts it",
                )
            return blocked_route()
        if value(answers, key, "pause"):
            return wait("owner_pause", evidence(answers, key, "pause"))
        if not value(answers, key, "resolved"):
            if research_holder(lane) and value(answers, key, "owner") == "assigned-researcher":
                return {
                    **need, "kind": "recover", "pick": "holder", "chat": holder,
                    "research_operation": str(value(answers, key, "operation")),
                }
            return blocked_route()
        if workflow in RESEARCH and presence == "idle":
            return {**need, "kind": "recover", "pick": "holder", "chat": holder}
        return retest()
    if state in {"review_pending", "review_failed"}:
        if not holder:
            return reconciliation(need, "identify and bind the author before choosing an independent reviewer")
        if not lane.get("request"):
            return reconciliation(need, "the review lacks its original frozen request")
        return review_start()
    if state in {"paused", "review_issued", "stalled"}:
        if state == "review_issued" and presence == "idle":
            receive = shlex.join(["speckit-flow", "receive", run])
            return send(
                "holder",
                f"{PULL} && cd ~/repo/{shlex.quote(checkout)} && {receive}",
            )
        if presence == "idle":
            if workflow in RESEARCH or state == "stalled":
                return {**need, "kind": "recover", "pick": "holder", "chat": holder}
            return send("holder", resume(holder))
        if workflow == "review":
            chosen = value(answers, key, "reviewer")
            if chosen == "new":
                return review_session()
            if not lane.get("author") or chosen == lane["author"]:
                return reconciliation(need, "the reviewer cannot supply its own independent review")
            return send("chosen", resume(), str(chosen), exclude=(lane["author"],))
        if presence == "absent":
            if value(answers, key, "current"):
                return send("idle", resume())
            return route(
                "planning",
                f"Run {run} is held by {holder}, which is no longer a chat of the project, and is not the current work of its task. The feature's planning authority reconciles the holder against the current task before any replacement. Preserve the original obligation.",
                f"{state} run {run} ({workflow}) in {lane['repository']} {checkout}",
                evidence(answers, key, "current"),
            )
        # Only allocator-confirmed current assignments reach this branch.
        # Updating an old timestamp is not a prerequisite of rebinding.
        return send("idle", resume())
    if state == "failed":
        line = worker(checkout, "speckit-flow", "resume", run)
        return send("holder" if presence == "idle" else "idle", line)
    if state == "unsettled":
        return planning(
            f"Proof run {run} ended at proposition-not-settled-failure. Its proposition does not change, and the task gets no other proof run on its present plan revision. The feature's planning authority approves a new plan revision that puts the child propositions of decomposition.json ahead of the task, and preserves the original obligation. Attempts: {checkout}/.specify/workflows/runs/{run}/attempts.md; decomposition, when the run reduced P: {checkout}/.specify/workflows/runs/{run}/decomposition.json."
        )
    if state in {"retired_workflow", "exhausted"}:
        if repository["allocation"] == "ready" and not repository["started"]:
            return wait(
                "repository_start",
                "allocations.json is ready; the repository start supersedes the task",
            )
        return planning(
            f"Run {run} ({workflow}) is {state} and allocations.json of cycle {cycle} is {repository['allocation']}: {repository['reason']}. The feature's planning authority reconciles this exact task, preserving its full acceptance criteria. Nothing starts for this task until that plan revision exists or its allocation is ready."
        )
    if state == "running":
        return {**need, "kind": "recover", "pick": "holder" if presence == "idle" else "idle",
                "chat": holder if presence == "idle" else ""}
    return reconciliation(need, f"unrecognized lane state {state} of {key}")


def repository_need(
    name: str,
    repository: Record,
    answers: dict[str, Record],
    lanes: list[Record],
    run: Path,
    order: int,
) -> Need | None:
    head = repository.get("head") or {}
    unit = ":".join(str(head[k]) for k in ("feature", "task", "artifact") if head.get(k))
    need: Need = {
        "key": f"repository:{name}",
        "work_unit": unit or repository.get("issue") or name,
        "holder": None,
        "repository": name,
        "checkout": ".",
        "run_id": None,
        "state": str(repository["allocation"]),
        "order": order,
    }
    allocation = repository["allocation"]
    if repository.get("repair"):
        return reconciliation(need, f"{repository['repair']} owner for {repository.get('issue')}: {repository['reason']}")
    if allocation == "tree_error":
        work = f"Repair the issue tree of {name} on this host. Read the diagnostic with `itree next {name} --json`, follow `itree help maintenance` and `itree triage {name}` with its ledger comment, check each intended parent live, and verify parent and milestone after each change. Preserve every open obligation and its acceptance conditions. Never close a task to restore reachability. Send nothing to a chat. Record a fresh successful `itree next {name} --json` and a doctor result with no errors as evidence."
        return {**need, "kind": "work", "work": work}
    if not repository["chats"] and (repository.get("issue") or allocation == "no_index"):
        return reconciliation(need, "no registered holder in the project; restore provider binding")
    if allocation == "no_index":
        return {
            **need,
            "kind": "send",
            "pick": "idle",
            "line": f"{PULL} && cd ~/repo && speckit-flow lanes",
            "exclude": [],
        }
    if allocation == "ready" and not repository["started"]:
        snapshot = run / "openmath-lanes.json"
        return {
            **need,
            "kind": "start",
            "pick": "idle",
            "capacity": True,
            "command": f'line="$(speckit-flow allocate --lanes {shlex.quote(str(snapshot))} {name} --holder @CHAT@)" && openmath-status say --if-idle --json {project(name)}/@CHAT@ "$line"',
            "exclude": [],
        }
    if f"{name}:remediation" not in answers:
        return None
    issue = issue_slug(str(repository["issue"]))
    assignment = f"{issue}:not-ready-allocation-remediation"
    intake = f"Allocation refusal from {run.name}: {repository['reason']}. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair."
    outcome = value(answers, name, "remediation")
    if outcome == "diagnosis-completed":
        return reconciliation(
            need, f"diagnosis-only remediation; retained owner {value(answers, name, 'remediation-owner')}; refusal: {intake}"
        )
    if outcome == "repair-verified":
        prior = str(value(answers, name, "remediation-run"))
        retained = f"Retained completion evidence: .specify/workflows/runs/{prior}/delivery.json. The original cycle and reason remain the original allocation record."
        line = f"{PULL} && cd ~/repo && {shlex.join(['speckit-flow', 'start', '--workflow', 'owner-sdd', '--commission-first', '--holder', '@CHAT@', assignment + ':' + prior])} && printf '%s\\n' {shlex.quote(intake)} {shlex.quote(retained)}"
    else:
        line = f"{PULL} && cd ~/repo && {shlex.join(['speckit-flow', 'start', '--workflow', 'owner-sdd', '--commission-first', '--holder', '@CHAT@', assignment])} && printf '%s\\n' {shlex.quote(intake)}"
    return {
        **need,
        "kind": "send",
        "pick": "idle",
        "line": line,
        "capacity": True,
        "exclude": [],
    }


def subject(need: Need) -> Need:
    fields = ("key", "repository", "checkout", "run_id", "work_unit", "holder", "state", "step", "updated")
    return {k: need[k] for k in fields if k in need}


def waiting(need: Need, kind: str, detail: str) -> Need:
    """Project only identifiers into a refusal. No executable payload survives."""
    return {
        **subject(need),
        "kind": "wait",
        "wait": {"kind": kind, "evidence": detail},
    }


def reconciliation(need: Need, reason: str) -> Need:
    return {
        **need, "kind": "work",
        "work": f"Reconcile {need['repository']} at {need['key']} with the planning or infrastructure owner. "
        f"Check the fresh native record, governing issue, task list, assignment and receipt. Diagnostic: {reason}. "
        "Repair the binding, authority or ordering defect in place. Preserve the original task and its full acceptance "
        "criteria. Verify the original operation. Do not skip, mark complete, dispatch, unblock or take over research.",
    }


def assign(needs: list[Need], observed: Record, expected: dict[str, str]) -> dict[str, Need]:
    """Apply the generated admission relation once per repository.

    Allocation and delegation fix the expected subject before capacity is
    inspected. A refusal cannot promote a different candidate. Active agents
    consume no additional VM capacity.
    """
    agents = set(observed["agents"])
    decided: dict[str, Need] = {}
    used: set[str] = set()
    for need in needs:
        key, name, kind = need["key"], need["repository"], need["kind"]
        if kind == "wait":
            decided[key] = waiting(need, need["wait"]["kind"], need["wait"]["evidence"])
            continue
        repo = observed["repositories"][name]
        chats = repo["chats"]
        busy = repo["busy"] or any(chat["state"] != "idle" for chat in chats)
        # The host may inspect a stranded queue without executing its contents.
        queued = any(chat["queued"] for chat in chats) and not need.get("reconciliation")
        limited = observed["limited"] and kind != "work"
        head = expected.get(name, "")
        if not authorized(head, key, busy, queued, limited, name in used):
            if key != head or name in used:
                decided[key] = waiting(need, "order", f"only {head or 'the unresolved assignment'} may act")
            elif busy or queued:
                decided[key] = waiting(need, "active_writer", "the repository has busy or queued work")
            else:
                decided[key] = waiting(need, "quota", "a provider usage meter is at 100 percent")
            continue
        used.add(name)
        if kind == "work":
            decided[key] = need
            continue
        if kind not in {"new", "send", "start", "recover"}:
            decided[key] = waiting(need, "order", f"unknown operation {kind}")
            continue
        candidates = [
            row for row in chats
            if row["chat"] not in need.get("exclude", [])
            and valid_ref(row.get("ref"), row["chat"])
            and (need.get("pick") == "idle" or row["chat"] == need.get("chat"))
            and re.fullmatch(r"[A-Za-z0-9_.-]+", row["chat"])
        ]
        if kind == "new":
            if not chats or not all(valid_ref(row.get("ref"), row["chat"]) for row in chats):
                decided[key] = reconciliation(subject(need),
                                              "establish the exact provider team and project before session creation")
                continue
            model = ["--model", need["model"]] if need.get("model") else []
            command = shlex.join(["openmath-status", "new", name, "--json", *model, "--text", need["line"]])
            if "@CHAT@" in command:
                decided[key] = waiting(need, "no_chat", "unbound holder")
                continue
            decided[key] = {**need, "command": command, "ref": chats[0].get("ref") if chats else None,
                            "sessions": [chat["chat"] for chat in chats]}
            continue
        if not candidates:
            decided[key] = reconciliation(subject(need), "restore the authorized holder and exact provider reference")
            continue
        row = min(candidates, key=lambda row: f"{project(name)}/{row['chat']}" not in agents)
        chat = row["chat"]
        target = f"{project(name)}/{chat}"
        decision = {**need, "chat": chat, "ref": row.get("ref")}
        if kind == "start":
            decision["command"] = need["command"].replace("@CHAT@", chat)
        elif kind == "send":
            decision["command"] = shlex.join([
                "openmath-status", "say", "--if-idle", "--json", target, need["line"].replace("@CHAT@", chat),
            ])
        decided[key] = decision
    return decided


def maintenance_need(observed: Record, answers: dict[str, Record]) -> Need | None:
    facts_ = observed["maintenance"]
    lanes = {lane["key"]: lane for lane in observed["lanes"]}
    if facts_["resume"]:
        lane = lanes[facts_["resume"]]
        target = f"{project(lane['repository'])}/{lane['holder']}"
        line = f"{PULL} && cd ~/repo/{shlex.quote(lane['checkout'])} && {shlex.join(['speckit-flow', 'next', lane['run_id'], '--holder', lane['holder']])}"
    elif facts_["candidates"]:
        chosen = (
            answers["maintenance:pass"]["value"]
            if "maintenance:pass" in answers
            else facts_["candidates"][0]["target"]
        )
        candidate = next(
            candidate
            for candidate in facts_["candidates"]
            if candidate["target"] == chosen
        )
        target, line = candidate["target"], candidate["line"]
    else:
        return None
    names = [name for name in observed["repositories"] if project(name) == target.split("/", 1)[0]]
    if len(names) != 1:
        return None
    return {
        "key": "maintenance", "repository": names[0], "checkout": "",
        "run_id": facts_["resume"], "state": "maintenance",
        "kind": "send", "pick": "holder", "chat": target.split("/", 1)[1], "line": line,
    }


def producer(
    need: Need, lanes: list[Record], repository: Record, answers: dict[str, Record],
    attempts: dict[str, list[Record]], cycle: str,
) -> Need:
    """Serve one immediate prerequisite of the admitted operation."""
    claim = need["claim"]
    name, identity = need["repository"], claim["identity"]
    key = f"{name}:{identity}"
    consumer = next(lane for lane in lanes if lane["key"] == need["key"])
    holder = consumer.get("holder")
    helpers = [lane for lane in lanes if lane.get("work_unit") == identity]
    operation = f"{claim['subject']}. Operation: {claim['operation']}. Evidence: {claim['reading']}."
    repair = {"key": key, "repository": name, "checkout": need["checkout"], "state": "prerequisite",
              "work_unit": identity, "holder": holder}
    if holder and consumer["presence"] != "idle":
        return reconciliation(repair, operation + " Restore the original holder or fence its assignment first.")
    if claim["recursive"] or len(helpers) > 1:
        return reconciliation(repair, operation + " Reconcile the existing producer. Do not open another investigation.")
    if helpers:
        helper = helpers[0]
        if (helper["workflow"] != "systemic-investigation"
                or helper["checkout"] != need["checkout"] or not helper["run_id"]):
            return reconciliation(repair, operation + " Existing producer has no matching native binding.")
        if holder and helper.get("holder") != holder:
            return reconciliation(repair, operation + " Reconcile different producer and consumer holders "
                                  "and fence the previous assignment before any handoff.")
        action = lane_need(helper, answers, repository, cycle, False)
        if nested := action.get("claim"):
            return reconciliation(repair, operation + f" Existing producer {helper['key']} requires "
                                  f"{nested['owner']}: {nested['operation']} ({nested['reading']}). "
                                  "Resolve the existing prerequisite without opening another investigation.")
        return action
    earlier = attempts.get(key, [])
    owner = ROUTES[claim["owner"]]
    charge = (f"Assignment {identity}, attempt {len(earlier) + 1}. Owner: {owner}. "
              "Restore only this prerequisite of the original operation in the authorized environment. "
              "Verify it at the original consumer. No later task, new investigation, unblocking or research.")
    if earlier:
        last = earlier[-1]
        charge += (f" Delivery in cycle {last['cycle']} to {last['chat']} left no open run. "
                   "Check its actual return and repair the failed mechanism.")
    start = ("speckit-flow", "start", "--workflow", "systemic-investigation")
    told = " && " + shlex.join(["printf", "%s\\n", operation, charge])
    return {
        **repair, "run_id": None, "kind": "send",
        "pick": "holder" if holder else "idle", "chat": holder or "",
        "attempt": len(earlier) + 1,
        "line": worker(need["checkout"], *start, "--holder", "@CHAT@", identity) + told,
    }


def ordered_decisions(
    observed: Record, answers: dict[str, Record], attempts: dict[str, list[Record]], run: Path,
) -> dict[str, Need]:
    """Keep every obligation visible, with one admissible operation per project."""
    maintenance = maintenance_need(observed, answers)
    needs: dict[str, Need] = {}
    expected: dict[str, str] = {}
    dependencies = {}
    for name, repository in observed["repositories"].items():
        lanes = local_lanes(observed, name)
        primary, error = admitted_lane(repository, lanes)
        current_unit = primary["key"] if primary else str(repository.get("head") or repository["reason"])
        for lane in lanes:
            needs[lane["key"]] = waiting(lane, "order", f"await the original ordered obligation {current_unit}")
        key = f"repository:{name}"
        base = {"key": key, "repository": name, "checkout": ".", "state": str(repository["allocation"])}
        if repository["busy"]:
            hold = primary or base
            needs[hold["key"]] = waiting(hold, "active_writer", "the repository has busy work")
            continue
        pending = observed.get("pending_receipts", {}).get(name)
        queues = {chat["chat"]: chat["queued"] for chat in repository["chats"] if chat["queued"]}
        if queues or pending:
            operation = reconciliation(
                {**base, "reconciliation": "provider", "pending": pending,
                 "work_unit": (primary or {}).get("work_unit"),
                 "holder": (primary or {}).get("holder")},
                f"Resolve the provider record for pending receipt {pending} or stranded queue {queues}. "
                "Inspect the exact project, session, message, native assignment and delivery log. "
                "Do not withdraw, replay or replace queued work. Restore the holder binding or document the "
                "external obstacle. A pending ticket requires provider_result containing cycle, key, repository, "
                "command_sha256, exact chat reference, message_id and outcome delivered. "
                "The provider log must show a matching user record and delivered record for that exact ID. "
                "Use obstacle whenever the provider cannot establish that result.",
            )
        elif error:
            operation = reconciliation(base, error)
        elif primary:
            operation = lane_need(primary, answers, repository, run.name, True)
        else:
            operation = repository_need(name, repository, answers, lanes, run, len(needs))
            if not operation and (repository["allocation"] != "not_ready" or repository.get("issue")):
                operation = reconciliation(base, "the ordered assignment has no executable allocation")
            if not operation:
                repairs = [lane for lane in lanes if lane["workflow"] == MAINTENANCE]
                if len(repairs) == 1 and repairs[0]["state"] in SETTLED | {"blocked", "failed"}:
                    operation = lane_need(repairs[0], answers, repository, run.name, maintenance is None)
                elif any(lane["workflow"] != MAINTENANCE for lane in lanes):
                    operation = reconciliation(base, "open native obligations remain without an ordered issue")
        if not operation:
            continue
        if "claim" in operation:
            action = producer(operation, lanes, repository, answers, attempts, run.name)
            dependencies[operation["key"]] = action["key"]
            needs[operation["key"]] = waiting(operation, "prerequisite", action["key"])
            operation = action
        prior = observed.get("recurring", {}).get(operation["key"])
        # Preserve a real pause, a pending provider ticket and any newly available producer.
        if (prior and not pending and not queues and operation["kind"] in {"recover", "work"}
                and all(prior[k] == operation.get(k) for k in prior)):
            operation = reconciliation(subject(operation),
                "Repeated failure at this same occurrence. Have the engineering owner repair the failing "
                "mechanism, then check the original operation. " + operation.get("work", ""))
        expected[name] = operation["key"]
        needs[operation["key"]] = operation
    if maintenance:
        name = maintenance["repository"]
        expected.setdefault(name, maintenance["key"])
        needs["maintenance"] = maintenance
    decisions = assign(list(needs.values()), observed, expected)
    for consumer, key in dependencies.items():
        action = decisions[key]
        detail = action.get("wait", {}).get("evidence") or "requires its own confirmed result"
        decisions[consumer]["wait"]["evidence"] = f"producer {key}: {action['kind']}, {detail}"
    return decisions


def effect_enabled(need: Need, observed: Record, fleet: list[Record], native: Record | None,
                   limited: bool, expected: str) -> bool:
    """Revalidate holder, project occupancy and the original native assignment."""
    name = need["repository"]
    chats = [row for row in fleet if (row.get("repository") or {}).get("repository") == name]
    busy = any(row["active_swarms"] or (row["live"] and row["state"] != "Idle") for row in chats)
    queued = any(row["queue"] for row in chats)
    if need["kind"] == "new":
        if {row["ref"]["session"] for row in chats} != set(need["sessions"]):
            return False
    else:
        ref = need.get("ref")
        if (not ref or ref.get("session") != need["chat"]
                or sum(row["ref"] == ref for row in chats) != 1):
            return False
    repository = observed["repositories"][name]
    original = local_lanes(observed, name)
    _, error = admitted_lane(repository, original)
    if error or (native is None and repository["allocation"] != "no_index"):
        return False
    if native is not None:
        latest = [
            {**row, "repository": name, "checkout": checkout, "holder": row.get("holder")}
            for checkout, entries in native.items() for row in entries
        ]
        # Reject a new competing run, a changed refusal and a changed block,
        # including changes in the original consumer of a routed prerequisite.
        if len(latest) != len(original):
            return False
        for lane in original:
            match = [row for row in latest if row.get("run_id") == lane["run_id"]
                     and row["checkout"] == lane["checkout"] and row.get("work_unit") == lane["work_unit"]]
            if len(match) != 1:
                return False
            row = match[0]
            if lane["run_id"] and (lane["key"] == need["key"] or lane["run_id"] in repository["head"].get("run_ids", [])):
                if not matches_epoch(lane, row):
                    return False
            if (row.get("state") != lane["state"] or row.get("updated") != lane["updated"]
                    or row.get("block", "") != lane.get("block", "")
                    or row.get("workflow") != lane["workflow"]):
                return False
    return authorized(expected, need["key"], busy, queued, limited, False)


def confirm_effect(run: Path, key: str) -> Need:
    """Recompute admission from the sealed inputs, then check fresh native and provider evidence."""
    observed, plan = read(run / "facts.json"), read(run / "plan.json")
    answers = read(run / "answers.json") if (run / "answers.json").is_file() else {}
    reproduced = ordered_decisions(observed, answers, attempts_before(run), run)
    decision = reproduced[key]
    name = decision["repository"]
    if (decision["kind"] not in {"recover", "start", "send", "new"}
            or decision != plan["decisions"].get(key)
            or sum(d["repository"] == name and d["kind"] != "wait"
                   for d in plan["decisions"].values()) != 1):
        raise ValueError("the decision is no longer the unique ordered operation")
    subprocess.run([str(Path.home() / "ai/scripts/speckit-flow"), "allocate", "--check",
                    "--lanes", str(run / "openmath-lanes.json"), name],
                   capture_output=True, check=True, timeout=120)
    native = None
    if observed["repositories"][name]["indexed"]:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "lanes.json"
            subprocess.run(["openmath-status", "files", "get", name, ".specify/workflows/lanes.json",
                            "--output", str(path)], capture_output=True, check=True, timeout=60)
            native = read(path)

    def fresh(*args: str) -> JsonValue:
        return json.loads(subprocess.check_output(["openmath-status", *args], timeout=60, text=True))

    meter = fresh("meter")["rows"]
    fleet = fresh("status", "--json")
    if not effect_enabled(decision, observed, fleet, native,
                          not meter or any(row["pct_used"] >= 100 for row in meter), key):
        raise ValueError("the assignment, usage meter or holder changed before delivery")
    return decision


def decide(run: Path) -> None:
    observed = read(run / "facts.json")
    answers = read(run / "answers.json") if (run / "answers.json").is_file() else {}
    decided = ordered_decisions(observed, answers, attempts_before(run), run)
    maintenance = decided.get("maintenance")
    if maintenance and maintenance["kind"] == "send":
        chat = f"{project(maintenance['repository'])}/{maintenance['chat']}"
        (run / "maintenance.json").write_text(json.dumps({"chat": chat}))
    commands = [
        {"id": key, "command": need["command"]}
        for key, need in decided.items()
        if need["kind"] in {"send", "recover", "start", "new"} and need.get("command")
    ]
    work = [
        {"id": key, "work": need["work"]}
        for key, need in decided.items()
        if need["kind"] == "work"
    ]
    recover = [key for key, need in decided.items() if need["kind"] == "recover"]
    plan = {
        "decisions": decided,
        "commands": commands,
        "work": work,
        "recover": recover,
        "used": sorted(
            {
                f"{project(need['repository'])}/{need['chat']}"
                for need in decided.values()
                if need.get("chat")
                and need["kind"] in {"send", "recover", "start"}
            }
        ),
    }
    (run / "plan.json").write_text(json.dumps(plan, indent=1))
    script = [
        "set -u",
        f"cd {shlex.quote(str(Path.cwd()))}",
        f"mkdir -p {shlex.quote(str(run / 'receipts'))}",
    ]
    for row in commands:
        receipt = shlex.quote(str(receipt_file(run, row["id"])))
        guard = shlex.join(["python3", str(Path(__file__).resolve()), "check-effect", str(run), row["id"]])
        command = row["command"]
        if decided[row["id"]]["kind"] == "start":
            command = command.replace(" && openmath-status say", f""" && printf '%s' "$line" > {receipt}.payload && openmath-status say""")
        # Reserve each command once, including across interrupted or concurrent
        # invocations. A crash leaves an unconfirmed result for reconciliation.
        script.append(
            f'if [ ! -e {receipt}.exit ] && mkdir {receipt}.claim 2>/dev/null; then '
            f'printf "125\\n" > {receipt}.exit; '
            f'( {guard} && {command} ) > {receipt}.out 2> {receipt}.err; '
            f'printf "%s\\n" "$?" > {receipt}.exit; fi'
        )
    (run / "actions.sh").write_text("\n".join(script) + "\n")
    listing = (
        "\n".join(f"- `{row['id']}`: `{row['command']}`" for row in commands)
        or "- none"
    )
    tasks = "\n".join(f"- `{row['id']}`: {row['work']}" for row in work) or "- none"
    print(
        json.dumps(
            {
                "commands": len(commands),
                "work": len(work),
                "recover": len(recover),
                "acts": "yes" if commands or work else "no",
                "has_commands": "yes" if commands else "no",
                "has_work": "yes" if work else "no",
                "decisions": len(decided),
                "listing": listing,
                "tasks": tasks,
            }
        )
    )


def check_receipts(run: Path, *, include_work: bool = True) -> None:
    plan = read(run / "plan.json")
    errors = []
    sent = []
    failed = []
    for row in plan["commands"]:
        receipt = receipt_file(run, row["id"])
        exit_file = Path(str(receipt) + ".exit")
        if not exit_file.is_file():
            errors.append(f"{row['id']} has no recorded exit status; run actions.sh")
            continue
        status = exit_file.read_text().strip()
        result = read_receipt(run, row["id"], plan["decisions"][row["id"]])
        if result is None:
            error = Path(str(receipt) + ".err")
            failed.append({
                "id": row["id"], "exit": int(status) if status.isdecimal() else None,
                "outcome": "skipped" if status == "3" else "unconfirmed",
                "error": error.read_text(errors="replace").strip() if error.is_file() else "",
            })
            continue
        sent.append({"id": row["id"], "exit": 0, "message_id": result["message_id"]})
    work = plan["work"] if include_work else []
    done = read(run / "work.json") if work and (run / "work.json").is_file() else {}
    checked = {}
    for row in work:
        result = done.get(row["id"])
        ticket = plan["decisions"][row["id"]].get("pending")
        if ticket and isinstance(result, dict) and result.get("outcome") == "done":
            if verify_provider_result(ticket, result):
                checked[row["id"]] = result
            else:
                errors.append(f"{row['id']} lacks a verified provider delivery; record obstacle if unresolved")
        if (
            not isinstance(result, dict)
            or result.get("outcome") not in {"done", "obstacle"}
            or not str(result.get("evidence", "")).strip()
        ):
            errors.append(
                f"{row['id']} needs work.json with outcome done or obstacle and its evidence"
            )
    if errors:
        raise SystemExit("\n".join(errors))
    if checked:
        (run / "verified-deliveries.json").write_text(json.dumps(checked, indent=1))
    print(json.dumps({"executed": sent, "failed": failed, "work": len(work)}))


ACHIEVED = ["changed-source", "relevant-check", "exact-obstacle", "status-only", "none"]
OBSTACLES = ["construction", "premise", "review", "tool", "job", "pause", "capacity"]
JOBS = ["pending", "failed", "succeeded"]
CONTINUE = "Follow only the current authorized step and the displayed recovery instruction. Preserve the original assignment and its acceptance checks. Verify the result at its consumer. Advance only with the required evidence or record the precise external obstacle with speckit-flow block."
CONFINED = "Work on the assigned source now using only installed inputs. No fetch, build, export or advance into a check. Leave the complete native checks pending. Preserve actual edits and record the first unmet prerequisite."
DELIVERY = "Complete only the identified native delivery of the already reviewed artifact. Run its required ordinary focused artifact check and normal bounded commit/push checks using installed inputs, publish through the existing repository path and verify the exact published artifact. No new artifact, review, dependency download, build, export or full local suite. If any required operation does not fit or lacks an input, preserve the candidate and record the precise obstacle; do not bypass a check. Stop at the end of this delivery."
RETEST = "Verify the changed prerequisite in the assigned environment, retest only the original blocked operation and use speckit-flow unblock only with successful consumer evidence. Preserve the original run, disk floor, pins and installations. No new pass or direct cleanup."


def stop_archived() -> None:
    agents = json.loads(
        subprocess.check_output(
            ["openmath-status", "vm", "agents", "--json"], text=True
        )
    )
    stopped = []
    for agent in agents:
        if agent["archived"]:
            subprocess.run(
                ["openmath-status", "stop", agent["chat"]],
                check=True,
                stdout=subprocess.PIPE,
            )
            stopped.append(agent["chat"])
    print(json.dumps({"stopped": stopped}))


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
        # Upload/readback can race a new turn. No authority survives such a change.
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
        # Persist an uncertain outcome before any provider side effect. A
        # restarted stage cannot resend an interrupted instruction blindly.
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
    if operation == "stop":
        stop_archived()
        return
    run = Path(argv[1])
    if operation == "check-effect":
        try:
            confirm_effect(run, argv[2])
        except (ValueError, TypeError, KeyError, OSError, subprocess.SubprocessError) as error:
            print(str(error), file=sys.stderr)
            raise SystemExit(3) from error
    elif operation == "holds":
        holds(run)
    elif operation == "compose":
        compose(run)
    elif operation == "dispatch":
        dispatch(run)
    elif operation == "collect":
        collect(run)
    elif operation == "answers":
        check_answers(run)
    elif operation == "decide":
        decide(run)
    elif operation in {"command-receipts", "receipts"}:
        check_receipts(run, include_work=operation == "receipts")
    else:
        raise SystemExit(f"Unknown operation {operation}")


if __name__ == "__main__":
    main(sys.argv[1:])
