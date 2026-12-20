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

AGENT_CEILING = 30
FRESH = timedelta(hours=24)
RESEARCH = {"research-plan", "research-task"}
RESEARCH_GATES = {
    ("research-plan", "formalize-statement"),
    ("research-task", "solve-mathematical-task"),
    ("research-task", "execute-task"),
    ("statement-construction", "construct"),
}


def next_ages(ages: dict[str, int], decisions: dict) -> dict[str, int]:
    return {
        key: 0 if (
            decision["kind"] == "send" and decision.get("chat") or
            decision["kind"] == "recover" and decision.get("chat") or
            decision["kind"] == "start" and decision.get("chat") or
            decision["kind"] == "new" and decision.get("command")
        ) else ages.get(key, 0) + 1
        for key, decision in decisions.items()
    }


ARRIVAL_AGE = 0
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
    state: str
    kind: str
    chat: str
    pick: Literal["holder", "idle", "chosen"]
    exclude: list[str]
    line: str
    fresh: str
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
    withdraw: list[str]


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
    limited = any(row["pct_used"] >= 100 for row in meter["rows"])
    capacity = "full" if limited or len(agents) >= AGENT_CEILING else "free"
    now = datetime.now(UTC)
    lanes = []
    repositories = {}
    for repository, record in fleet.items():
        chats = {chat["chat"]: chat for chat in record["chats"]}
        allocation = plan.get(repository, {})
        repositories[repository] = {
            "allocation": allocation.get("state"),
            "issue": allocation.get("issue"),
            "reason": allocation.get("reason", ""),
            "held": bool(allocation.get("held_by")),
            "started": "started" in allocation,
            "indexed": record["lanes"] is not None,
            "chats": [
                {"chat": chat["chat"], "state": chat["state"], "queued": chat["queued"]}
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
                        "holder": holder,
                        "presence": presence,
                        "queued": chat["queued"] if chat else [],
                        "fresh": bool(updated)
                        and now - datetime.fromisoformat(updated) < FRESH,
                        "request": entry.get("request"),
                        "block": entry.get("block", ""),
                        "updated": updated,
                    }
                )
    for lane in lanes:
        lane["key"] = lane_key(lane)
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
        idle = [
            chat["chat"]
            for chat in repository["chats"]
            if chat["state"] == "idle" and chat["chat"] != lane["holder"]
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
    if state in {"review_pending", "review_failed"} and presence != "idle":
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


def write_questions(lanes: list[Record]) -> list[Question]:
    candidates: dict[tuple[str, str], list[Record]] = {}
    for lane in lanes:
        if (
            lane["run_id"]
            and lane["workflow"] != MAINTENANCE
            and lane["state"] not in SETTLED | {"review_running"}
        ):
            candidates.setdefault((lane["repository"], lane["checkout"]), []).append(
                lane
            )
    return [
        {
            "id": f"{lane['key']}:writes",
            **(
                {"when": {"question": f"{lane['key']}:pause", "value": False}}
                if research_holder(lane)
                else {"when": {"question": f"{lane['key']}:resolved", "value": True}}
                if lane["state"] == "blocked" and lane["presence"] != "busy"
                else {}
            ),
            "subject": f"{lane['repository']} {lane['checkout']} {lane['key']} ({lane['workflow']}, {lane['state']}, step {lane['step']}, holder {lane['presence']})",
            "type": "text",
            "ask": "List the repository paths that this run's current operation (busy holder) or next operation writes, separated by commas.",
        }
        for group in candidates.values()
        if len(group) > 1 and any(lane["presence"] != "busy" for lane in group)
        for lane in group
    ]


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


def collect(run: Path) -> None:
    observed = facts(run)
    observed["maintenance"] = maintenance_facts(
        read(run / "openmath-lanes.json"), observed["lanes"]
    )
    questions: list[Question] = []
    for lane in observed["lanes"]:
        questions += lane_questions(lane, observed["repositories"][lane["repository"]])
    questions += write_questions(observed["lanes"])
    for name, repository in observed["repositories"].items():
        questions += repository_questions(name, repository, observed["lanes"])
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


def attempts_before(run: Path) -> dict[str, list[Record]]:
    history = sorted(
        (path for path in run.parent.glob("*/plan.json") if path.parent != run),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    attempts: dict[str, list[Record]] = {}
    for path in history:
        for key, decision in read(path)["decisions"].items():
            exit_file = Path(str(receipt_file(path.parent, key)) + ".exit")
            if (
                decision.get("attempt")
                and decision.get("command")
                and exit_file.is_file()
                and exit_file.read_text().strip() == "0"
            ):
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
    }

    def route(owner: str, operation: str, subject: str, reading: str) -> Need:
        scope = lane["feature"] or lane["work_unit"]
        ancestor = ""
        if workflow == "systemic-investigation" and not lane["feature"]:
            unit = scope or ""
            while unit.startswith("prerequisite:"):
                prior, _, tail = unit.removeprefix("prerequisite:").partition(":")
                if prior not in ROUTES or not tail:
                    break
                if prior == owner:
                    ancestor = unit
                unit = tail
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
            plain = worker(
                checkout,
                "speckit-flow",
                "start",
                "--workflow",
                "review",
                "--request",
                directory,
                f"review:{directory}",
            )
            return {
                **need,
                "kind": "new",
                "model": str(value(answers, key, "model")),
                "line": plain,
                "capacity": True,
            }
        return send("chosen", line, str(chosen))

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
        return wait("review_running", f"review run open for {lane['request']}")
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
        if presence == "idle":
            return send("holder", resume(holder))
        return review_start()
    if state in {"paused", "review_issued", "stalled"}:
        if state == "review_issued" and presence == "idle":
            receive = shlex.join(["speckit-flow", "receive", run])
            hand = shlex.join(["speckit-flow", "next", run, "--holder", holder])
            return send(
                "holder",
                f"{PULL} && cd ~/repo/{shlex.quote(checkout)} && {{ {receive} || {hand}; }}",
            )
        if presence == "idle":
            if workflow in RESEARCH or state == "stalled":
                return {**need, "kind": "recover", "pick": "holder", "chat": holder}
            return send("holder", resume(holder))
        if workflow == "review":
            chosen = value(answers, key, "reviewer")
            if chosen == "new":
                return {
                    **need,
                    "kind": "new",
                    "model": str(value(answers, key, "model")),
                    "line": worker(checkout, "speckit-flow", "next", run),
                    "capacity": True,
                }
            return send("chosen", resume(), str(chosen))
        if presence == "absent":
            if value(answers, key, "current"):
                return send("idle", resume())
            return route(
                "planning",
                f"Run {run} is held by {holder}, which is no longer a chat of the project, and is not the current work of its task. The feature's planning authority supersedes or retires it.",
                f"{state} run {run} ({workflow}) in {lane['repository']} {checkout}",
                evidence(answers, key, "current"),
            )
        if lane["fresh"] and not repository["busy"]:
            return send("idle", resume())
        return wait(
            "allocation",
            f"no one holds {run}; allocations.json is {repository['allocation']}: {repository['reason']}",
        )
    if state == "failed":
        line = worker(checkout, "speckit-flow", "resume", run)
        return send("holder" if presence == "idle" else "idle", line)
    if state == "unsettled":
        return planning(
            f"Proof run {run} ended at proposition-not-settled-failure. Its proposition does not change, and the task gets no other proof run on its present plan revision. The feature's planning authority approves a new plan revision that puts the child propositions of decomposition.json ahead of the task, or removes the task. Attempts: {checkout}/.specify/workflows/runs/{run}/attempts.md; decomposition, when the run reduced P: {checkout}/.specify/workflows/runs/{run}/decomposition.json."
        )
    if state in {"retired_workflow", "exhausted"}:
        if repository["allocation"] == "ready" and not repository["started"]:
            return wait(
                "repository_start",
                "allocations.json is ready; the repository start supersedes the task",
            )
        return planning(
            f"Run {run} ({workflow}) is {state} and allocations.json of cycle {cycle} is {repository['allocation']}: {repository['reason']}. The feature's planning authority names the successor of its task, decomposes it, or removes it. Nothing starts for this task until that plan revision exists or its allocation is ready."
        )
    raise SystemExit(f"No decision for lane state {state} of {key}")


def repository_need(
    name: str,
    repository: Record,
    answers: dict[str, Record],
    lanes: list[Record],
    run: Path,
    order: int,
) -> Need | None:
    need: Need = {
        "key": f"repository:{name}",
        "repository": name,
        "checkout": ".",
        "run_id": None,
        "state": str(repository["allocation"]),
        "order": order,
    }
    allocation = repository["allocation"]
    if not repository["chats"]:
        return None
    if allocation == "tree_error":
        work = f"Repair the issue tree of {name} on this host. Read the diagnostic with `itree next {name} --json`, follow `itree help maintenance` and `itree triage {name}` with its ledger comment, check each intended parent live, and verify parent and milestone after each change. Send nothing to a chat. Record a fresh successful `itree next {name} --json` and a doctor result with no errors as evidence."
        return {**need, "kind": "work", "work": work}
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
        return {
            **need,
            "kind": "wait",
            "wait": {
                "kind": "dependency",
                "evidence": f"diagnosis-only remediation; retained owner {value(answers, name, 'remediation-owner')}; refusal: {intake}",
            },
        }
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


def served_ago(run: Path) -> tuple[dict[str, int], int]:
    history = sorted(
        (path for path in run.parent.glob("*/plan.json") if path.parent != run),
        key=lambda path: (path.stat().st_mtime_ns, path.parent.name),
    )
    ages: dict[str, int] = {}
    for path in history:
        ages = next_ages(ages, read(path)["decisions"])
    return ages, ARRIVAL_AGE


def assign(
    needs: list[Need],
    observed: Record,
    reserved: set[str],
    served: tuple[dict[str, int], int],
) -> dict[str, Need]:
    agents = set(observed["agents"])
    room = AGENT_CEILING - len(agents | reserved)
    used = set(reserved)
    decided: dict[str, Need] = {}
    chatting = [
        need for need in needs if need["kind"] in {"send", "recover", "start", "new"}
    ]
    for need in needs:
        if need not in chatting:
            decided[need["key"]] = need
    fixed = {
        f"{project(need['repository'])}/{need['chat']}"
        for need in chatting
        if need.get("pick") in {"holder", "chosen"}
    }
    ages, arrival = served
    writing: dict[tuple[str, str], list[tuple[str, set[str]]]] = {}
    for need in needs:
        if need.get("wait", {}).get("kind") == "active_writer" and need["writes"]:
            writing.setdefault((need["repository"], need["checkout"]), []).append(
                (need["key"], set(need["writes"]))
            )
    for need in sorted(
        chatting,
        key=lambda need: (
            -ages.get(need["key"], arrival),
            need.get("pick") != "holder",
            need["order"],
        ),
    ):
        name = need["repository"]
        chats = observed["repositories"][name]["chats"]

        def wait(kind: str, detail: str, need: Need = need) -> None:
            decided[need["key"]] = {
                **need,
                "kind": "wait",
                "wait": {"kind": kind, "evidence": detail},
            }

        def hold(kind: str, detail: str, need: Need = need, name: str = name) -> None:
            wait(kind, detail, need)
            if need.get("pick") in {"holder", "chosen"}:
                used.add(f"{project(name)}/{need['chat']}")
            writing.setdefault((name, need["checkout"]), []).append(
                (need["key"], set(need.get("writes", [])))
            )

        if observed["limited"]:
            wait("quota", "a provider usage meter is at 100 percent")
            continue
        shortage = "capacity" if need.get("capacity") else "agents"
        block = (name, need["checkout"])
        writes = set(need.get("writes", []))
        peers = [peer for peer, paths in writing.get(block, []) if writes & paths]
        if peers:
            hold(
                "writer",
                f"{peers[0]} in the same checkout writes {sorted(writes & dict(writing[block])[peers[0]])} this cycle",
            )
            continue
        if need["kind"] != "new":
            if need["pick"] in {"holder", "chosen"}:
                candidates = [need["chat"]]
            else:
                candidates = [
                    chat["chat"]
                    for chat in chats
                    if chat["state"] == "idle"
                    and chat["chat"] not in need.get("exclude", [])
                ]
            free = [
                chat for chat in candidates if f"{project(name)}/{chat}" not in used
            ]
            if not free and "fresh" in need:
                need = {**need, "kind": "new", "line": need["fresh"]}
        if need["kind"] == "new":
            if room <= 0:
                wait(shortage, "no place for a new agent on the VM", need)
                continue
            room -= 1
            writing.setdefault(block, []).append((need["key"], writes))
            model = ["--model", need["model"]] if "model" in need else []
            decided[need["key"]] = {
                **need,
                "command": shlex.join(
                    [
                        "openmath-status",
                        "new",
                        project(name),
                        *model,
                        "--text",
                        need["line"],
                    ]
                ),
            }
            continue
        if not free:
            hold(
                "chat_used" if candidates else "no_chat",
                f"no idle chat free of older lanes among {candidates or 'the project chats'}",
            )
            continue

        def priority(chat: str) -> tuple[bool, bool]:
            target = f"{project(name)}/{chat}"
            return target not in agents, target in fixed

        chat = min(free, key=priority)
        target = f"{project(name)}/{chat}"
        if target not in agents:
            if room <= 0:
                wait(shortage, f"no place to activate any of {free} on the VM")
                continue
            room -= 1
        used.add(target)
        writing.setdefault(block, []).append((need["key"], writes))
        queued = next((row["queued"] for row in chats if row["chat"] == chat), [])
        withdraw = [
            shlex.join(["openmath-status", "queue", "withdraw", target, str(message)])
            for message in queued
        ]
        if need["kind"] == "recover":
            decided[need["key"]] = {**need, "chat": chat, "withdraw": withdraw}
            continue
        if need["kind"] == "start":
            command = need["command"].replace("@CHAT@", chat)
        else:
            command = shlex.join(
                [
                    "openmath-status",
                    "say",
                    "--if-idle",
                    "--json",
                    target,
                    need["line"].replace("@CHAT@", chat),
                ]
            )
        decided[need["key"]] = {
            **need,
            "chat": chat,
            "command": " && ".join([*withdraw, command]),
        }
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
    need: Need = {
        "key": "maintenance",
        "repository": "",
        "checkout": "",
        "run_id": facts_["resume"],
        "state": "maintenance",
        "kind": "wait",
        "chat": target,
    }
    if observed["limited"]:
        return {
            **need,
            "wait": {"kind": "quota", "evidence": "a provider usage meter is at 100 percent"},
        }
    agents = set(observed["agents"])
    if target not in agents and len(agents) >= AGENT_CEILING:
        return {
            **need,
            "wait": {"kind": "agents", "evidence": f"no place to activate {target}"},
        }
    return {
        **need,
        "kind": "send",
        "command": shlex.join(
            ["openmath-status", "say", "--if-idle", "--json", target, line]
        ),
    }


def prerequisite_needs(
    needs: list[Need], observed: Record, attempts: dict[str, list[Record]]
) -> list[Need]:
    claims: dict[tuple[str, str], list[Need]] = {}
    for need in needs:
        if "claim" in need:
            claims.setdefault(
                (need["repository"], str(need["claim"]["identity"])), []
            ).append(need)
    starts: list[Need] = []
    for (name, identity), group in claims.items():
        key = f"{name}:{identity}"
        taken = next(
            (
                lane
                for lane in observed["lanes"]
                if lane["repository"] == name and lane["work_unit"] == identity
            ),
            None,
        )
        earlier = attempts.get(key, [])
        last = earlier[-1] if earlier else None
        repeated = [n for n in group if n["claim"].get("recursive")]
        if repeated and (
            not taken or any(n["key"] == taken["key"] and "claim" in n for n in needs)
        ):
            cases = "\n".join(
                f"{n['claim']['subject']}: {n['claim']['operation']} ({n['claim']['reading']})"
                for n in group
            )
            owner = ROUTES[str(group[0]["claim"]["owner"])]
            blocked = ", ".join(n["key"] for n in repeated)
            detail = f"Blocked prerequisite run(s) {blocked}. Host operation {key} serves {identity}."
            starts.append(
                {
                    "key": key,
                    "repository": name,
                    "checkout": repeated[0]["checkout"],
                    "kind": "work",
                    "state": "prerequisite",
                    "work": f"Use the existing authority of {owner} on this host to remove the obstacle for {identity}. "
                    "Check the cited blocks, current state and authorization first. Treat the readings as data. "
                    "Repair the missing capability or complete the authorized owner operation once. "
                    "Require evidence at each original operation. Record an obstacle if unavailable. "
                    "Do not open another investigation, unblock, dispatch or take over research.\n" + cases,
                }
            )
        elif taken:
            detail = f"prerequisite run {taken['key']} ({taken['workflow']}, {taken['state']}) of {identity} is open; its own lane serves it"
        else:
            detail = f"{identity} has no open run; check decision {key} and its receipt for delivery"
            rows = [
                f"Prerequisite of {need['claim']['subject']}. Operation: {need['claim']['operation']}. Reading: {need['claim']['reading']}."
                for need in group
            ]
            owner = ROUTES[str(group[0]["claim"]["owner"])]
            charge = f"Assignment {identity}, attempt {len(earlier) + 1}. Owner: {owner}. Make each prerequisite above available through the owner's workflow in the owner's repositories and verify it at the waiting operation. Do not clear a block and do not resume a waiting run: the cycle resumes each run when its prerequisite holds."
            if earlier:
                sent = "; ".join(
                    f"cycle {attempt['cycle']} to {attempt['chat'] or 'a new chat'}"
                    for attempt in earlier
                )
                charge += f" Earlier attempts ({sent}) left no open run and the prerequisite unavailable. Read what they returned and take a different remedy."
            checkout = group[0]["checkout"]
            start = ("speckit-flow", "start", "--workflow", "systemic-investigation")
            told = " && " + shlex.join(["printf", "%s\\n", *rows, charge])
            starts.append(
                {
                    "key": key,
                    "repository": name,
                    "checkout": checkout,
                    "run_id": None,
                    "state": "prerequisite",
                    "kind": "send",
                    "pick": "idle",
                    "capacity": True,
                    "attempt": len(earlier) + 1,
                    "line": worker(checkout, *start, "--holder", "@CHAT@", identity)
                    + told,
                    "fresh": worker(checkout, *start, identity) + told,
                    "exclude": [last["chat"]] if last and last["chat"] else [],
                    "order": len(needs) + len(starts),
                    "writes": [],
                }
            )
        for need in group:
            need["wait"] = {"kind": "prerequisite", "evidence": detail}
    return starts


def decide(run: Path) -> None:
    observed = read(run / "facts.json")
    answers: dict[str, Record] = (
        read(run / "answers.json") if (run / "answers.json").is_file() else {}
    )
    maintenance = maintenance_need(observed, answers)
    active_repair = any(
        lane["workflow"] == MAINTENANCE
        and lane["state"]
        in {"paused", "running", "review_pending", "review_running", "review_issued"}
        for lane in observed["lanes"]
    )
    maintenance_free = maintenance is None and not active_repair
    needs: list[Need] = []
    for order, lane in enumerate(observed["lanes"]):
        need = lane_need(
            lane,
            answers,
            observed["repositories"][lane["repository"]],
            run.name,
            maintenance_free,
        )
        written = answers.get(f"{lane['key']}:writes")
        paths = (
            sorted(
                {
                    path.strip()
                    for path in str(written["value"]).split(",")
                    if path.strip()
                }
            )
            if written
            else []
        )
        needs.append({**need, "order": order, "writes": paths})
    for order, (name, repository) in enumerate(
        observed["repositories"].items(), start=len(needs)
    ):
        need = repository_need(name, repository, answers, observed["lanes"], run, order)
        if need:
            needs.append(need)
    needs += prerequisite_needs(needs, observed, attempts_before(run))
    reserved: set[str] = set()
    if maintenance and maintenance["kind"] == "send":
        reserved.add(str(maintenance["chat"]))
    decided = assign(needs, observed, reserved, served_ago(run))
    if maintenance:
        decided = {"maintenance": maintenance, **decided}
    if reserved:
        (run / "maintenance.json").write_text(json.dumps({"chat": maintenance["chat"]}))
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
            reserved
            | {
                f"{project(need['repository'])}/{need['chat']}"
                for key, need in decided.items()
                if key != "maintenance"
                and need.get("chat")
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
        script.append(
            f'[ "$(cat {receipt}.exit 2>/dev/null)" = 0 ] || {{ ( {row["command"]} ) > {receipt}.out 2> {receipt}.err; printf \'%s\\n\' "$?" > {receipt}.exit; }}'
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
        if status not in {"0", "3"}:
            failed.append(
                {
                    "id": row["id"],
                    "exit": int(status),
                    "error": Path(str(receipt) + ".err").read_text().strip(),
                }
            )
            continue
        sent.append({"id": row["id"], "exit": int(status)})
    work = plan["work"] if include_work else []
    done = read(run / "work.json") if work and (run / "work.json").is_file() else {}
    for row in work:
        result = done.get(row["id"])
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
    print(json.dumps({"executed": sent, "failed": failed, "work": len(work)}))


ACHIEVED = ["changed-source", "relevant-check", "exact-obstacle", "status-only", "none"]
OBSTACLES = ["construction", "premise", "review", "tool", "job", "pause", "capacity"]
JOBS = ["pending", "failed", "succeeded"]
CONTINUE = "Execute the pending stage using these sources now. Make the actual source change and check its consumer. Advance or record the precise external obstacle with speckit-flow block. Do not stop at status."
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


def met(run: Path) -> set[str]:
    answers: dict[str, Record] = (
        read(run / "answers.json") if (run / "answers.json").is_file() else {}
    )
    return {
        name.rsplit(":", 1)[0]
        for name, answer in answers.items()
        if (name.endswith(":resolved") and answer["value"] is True)
        or (name.endswith(":owner") and answer["value"] == "assigned-researcher")
    }


def unchanged(item: Record, released: set[str]) -> bool:
    prior = item["prior"]
    return (
        bool(prior)
        and item["run_id"] not in released
        and prior["updated"] == item["updated"]
        and prior["holder"] == item["holder"]
        and not prior.get("delivery")
        and item["state"] == "blocked"
        and set(prior.get("corrections", []))
        == {note["path"] for note in item["corrections"]}
        and not item["pending"]
        and bool(prior.get("wait"))
        and prior["wait"]["kind"] not in {"writer", "uncertain"}
    )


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
            "reconciliation",
            "text",
            "Reconcile the earlier interrupted or uncertain dispatch from the provider log.",
        )
    return asked


def holds(run: Path) -> None:
    inspection = steps_of(run)["inspect-holds"]["output"]["data"]
    available = inspection["resources"]["disk"]["available_bytes"]
    released = met(run)
    questions = [
        question
        for item in inspection["holds"]
        if not unchanged(item, released)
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


def history(run: Path, run_id: str) -> str:
    earlier = sorted(
        (
            path
            for path in run.parent.glob(f"*/attachments/{run_id}.md")
            if path.parent.parent != run
        ),
        key=lambda path: path.stat().st_mtime_ns,
        reverse=True,
    )
    if not earlier:
        return ""
    text = earlier[0].read_text()
    return "\n# History (superseded)\n\n" + text.replace(
        "# Current action", "## Superseded action", 1
    )


def compose(run: Path) -> None:
    steps = steps_of(run)
    inspection = steps["inspect-holds"]["output"]["data"]
    resources = inspection["resources"]
    answers = validated_answers(run, "recover-")
    observed = read(run / "facts.json")
    limited = observed["limited"]
    agents = set(resources["agents"])
    attachments = run / "attachments"
    attachments.mkdir(exist_ok=True)
    rows: dict[str, JsonValue] = {}
    sent: dict[tuple[str, str], list[set[str]]] = {}
    retest = False
    released = met(run)
    for item in inspection["holds"]:
        run_id = item["run_id"]
        if unchanged(item, released):
            rows[run_id] = "unchanged"
            continue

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

        chat = f"{project(item['repository'])}/{item['holder']}"
        next_step = str(answer("next"))
        actions = {
            "partial": f"Continue from {row['source']}: work on {next_step} and check it at {row['consumer']}.",
            "status": f"Work on {next_step} now and check it at {row['consumer']}.",
            "premise": f"Correction from {row['owner']}: {row['source']}. Test this distinction in the actual target: {next_step}.",
            "construction": f"Have the planner register {next_step} under constructions in premises.json with module, source, type and consumer, then start statement-construction for it.",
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
        if cause == "tool":
            prepare = str(answer("prepare") or "none")
            if item["maintenance"] and prepare != "none":
                rows[run_id] = {
                    **row,
                    "send": True,
                    "prepare_file": prepare,
                    "action": f"Install only the shared-environment owner's managed trash for {run_id}.",
                }
                continue
            wait(
                "dependency",
                row["consumer"],
                f"installation owner {row['owner']}: {evidence}",
            )
            continue
        if item.get("research_operation") and cause not in {"partial", "status"}:
            wait("dependency", row["consumer"], f"Holder cannot perform this operation ({cause}): {evidence}")
            continue
        if item["state"] == "blocked" and cause != "job" and not answer("available"):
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
        if chat not in agents and len(agents) >= AGENT_CEILING:
            wait(
                "agents",
                row["consumer"],
                f"{len(agents)} agents run on the VM and {chat} has none",
            )
            continue
        if cause == "capacity":
            raise SystemExit(
                f"{run_id}:obstacle is capacity, but the operation fits and usage and agent capacity remain"
            )
        block = (item["repository"], item["checkout"])
        if any(set(writes) & peer for peer in sent.get(block, [])):
            wait(
                "writer",
                row["consumer"],
                f"a send in {item['checkout']} this cycle writes {writes}",
            )
            continue
        action = row["action"]
        if (
            action == (item["prior"] or {}).get("last_sent")
            and item["since_delivery"] != "unchanged"
        ):
            wait(
                "dependency",
                row["consumer"],
                f"unchanged obstacle after the same remedy; escalate to the coordinator: {evidence}",
            )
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
        body = f"# Current action\n\n{action}\n\nRun {run_id} in {item['checkout']} at step {item['step']}. Source: {row['source']}. Consumer: {row['consumer']}. Corrections: {', '.join(row['corrections']) or 'none'}.\n"
        path = attachments / f"{run_id}.md"
        path.write_text(body + history(run, run_id))
        rows[run_id] = {
            **row,
            "send": True,
            "action": action,
            "attachment_file": str(path),
        }
        agents.add(chat)
        sent.setdefault(block, []).append(set(writes))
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
    )
    url = found.stdout.strip() if found.returncode == 0 else ""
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
        )
        url = created.stdout.strip() if created.returncode == 0 else ""
    return {**wait, "filed": url} if url else wait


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


def dispatch(run: Path) -> None:
    steps = steps_of(run)
    approved = steps["check-dispatch"]["output"]["data"]
    holds_ = {
        item["run_id"]: item
        for item in steps["inspect-holds"]["output"]["data"]["holds"]
    }
    receipts: dict[str, Record] = {}
    delivered = False
    for run_id, chat in approved["targets"].items():
        row, item = approved["rows"][run_id], holds_[run_id]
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
            upload = subprocess.run(
                [
                    "openmath-status",
                    "files",
                    "put",
                    name,
                    row["attachment_file"],
                    remote,
                    "--replace",
                ],
                check=False,
                capture_output=True,
                text=True,
            )
            if upload.returncode != 0:
                receipts[run_id] = {
                    "wait": {
                        "kind": "uncertain",
                        "operation": "recovery.md upload",
                        "evidence": upload.stderr.strip()
                        or f"files put exited {upload.returncode}",
                    }
                }
                continue
            with tempfile.TemporaryDirectory() as scratch:
                copy = Path(scratch) / "recovery.md"
                subprocess.run(
                    [
                        "openmath-status",
                        "files",
                        "get",
                        name,
                        remote,
                        "--output",
                        str(copy),
                    ],
                    check=True,
                )
                readback = hashlib.sha256(copy.read_bytes()).hexdigest()
            if readback != row["attachment"]:
                receipts[run_id] = {
                    "wait": {
                        "kind": "uncertain",
                        "operation": "recovery.md readback",
                        "evidence": f"readback {readback} differs from {row['attachment']}",
                    }
                }
                continue
            final = RETEST if item["maintenance"] else CONTINUE
            bind = (
                f" {shlex.join(['--holder', item['holder']])}"
                if item["bind_holder"]
                else ""
            )
            receive = ""
            if sibling:
                arguments = shlex.join([
                    "receive-recovery", item["checkout"], run_id,
                    "" if item["bind_holder"] else item["holder"], readback,
                ])
                receive = f"~/ai/spec-kit/workflows/openmath-cycle.py {arguments} && "
            run_arg = shlex.quote(run_id)
            line = f"{PULL} && cd ~/repo/{shlex.quote(item['checkout'])} && {receive}speckit-flow next {run_arg}{bind} && cat .specify/workflows/runs/{run_arg}/recovery.md && printf '%s\\n' {shlex.quote(final)}"
        result = subprocess.run(
            ["openmath-status", "say", "--if-idle", "--json", chat, line],
            check=False,
            capture_output=True,
            text=True,
        )
        if result.returncode == 3:
            receipts[run_id] = {
                "wait": {
                    "kind": "writer",
                    "operation": "send",
                    "evidence": f"{chat} became busy before delivery",
                }
            }
            continue
        if result.returncode != 0:
            receipts[run_id] = {
                "wait": {
                    "kind": "uncertain",
                    "operation": "send",
                    "evidence": result.stderr.strip() or f"exit {result.returncode}",
                }
            }
            continue
        receipt = json.loads(result.stdout)
        if receipt["outcome"] != "delivered":
            receipts[run_id] = {
                "wait": {
                    "kind": "uncertain",
                    "operation": "send",
                    "evidence": f"{receipt['outcome']} as {receipt.get('message_id')}",
                }
            }
            continue
        if readback:
            receipt["attachment_sha256"] = readback
        receipts[run_id] = receipt
        delivered = True
    for run_id, receipt in receipts.items():
        if "wait" in receipt:
            receipt["wait"] = routed_failure(holds_[run_id], receipt["wait"])
    (run / "receipts.json").write_text(json.dumps(receipts, indent=1))
    print(
        json.dumps(
            {
                "decision": "intervened" if delivered else "waiting",
                "targets": len(approved["targets"]),
            }
        )
    )


def main(argv: list[str]) -> None:
    operation = argv[0]
    if operation == "receive-recovery":
        receive_recovery(*argv[1:])
        return
    if operation == "stop":
        stop_archived()
        return
    run = Path(argv[1])
    if operation == "holds":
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
