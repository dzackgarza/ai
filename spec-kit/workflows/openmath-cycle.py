#!/usr/bin/env python3
import json
import shlex
import sys
from datetime import UTC, datetime, timedelta
from pathlib import Path
from typing import Literal, TypedDict

AGENT_CEILING = 30
FRESH = timedelta(hours=24)
RESEARCH = {"research-plan", "research-task"}
MAINTENANCE = "disk-repair"
PULL = "git -C ~/ai pull -q --ff-only"

REMEDIATION = ["none", "diagnosis-completed", "repair-verified"]
SERVED = {"send", "recover", "start"}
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
    model: str
    command: str
    work: str
    wait: Record
    record: Record
    capacity: bool
    order: int
    withdraw: list[str]


def read(path: Path) -> JsonValue:
    return json.loads(path.read_text())


def issue_slug(url: str) -> str:
    parts = url.rstrip("/").split("/")
    return f"{parts[-4]}/{parts[-3]}#{parts[-1]}"


def project(repository: str) -> str:
    return repository.split("/", 1)[1]


def lane_key(lane: Record) -> str:
    return str(lane["run_id"]) if lane.get("run_id") else "refused:" + str(lane["work_unit"])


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
            "chats": [{"chat": chat["chat"], "state": chat["state"], "queued": chat["queued"]} for chat in record["chats"]],
            "busy": any(chat["state"] == "busy" for chat in record["chats"]),
        }
        for checkout, entries in (record["lanes"] or {}).items():
            for entry in entries:
                holder = entry.get("holder")
                chat = chats.get(holder) if holder else None
                presence = "none" if not holder else "absent" if chat is None else chat["state"]
                updated = entry.get("updated")
                lanes.append({
                    "key": "", "repository": repository, "checkout": checkout,
                    "run_id": entry.get("run_id"), "workflow": entry["workflow"], "state": entry["state"],
                    "step": entry.get("step"), "work_unit": entry.get("work_unit"), "holder": holder,
                    "presence": presence, "queued": chat["queued"] if chat else [],
                    "fresh": bool(updated) and now - datetime.fromisoformat(updated) < FRESH,
                    "request": entry.get("request"), "block": entry.get("block", ""), "updated": updated,
                })
    for lane in lanes:
        lane["key"] = lane_key(lane)
    return {"capacity": capacity, "limited": limited, "agents": agents, "lanes": lanes, "repositories": repositories}


def carried_answers(run: Path, lanes: list[Record]) -> dict[str, Record]:
    earlier = sorted((path.parent for path in run.parent.glob("*/facts.json") if path.parent != run and (path.parent / "plan.json").is_file()), key=lambda path: (path / "plan.json").stat().st_mtime_ns, reverse=True)
    if not earlier:
        return {}
    prior = earlier[0]
    answered = {**(read(prior / "carried.json") if (prior / "carried.json").is_file() else {}), **(read(prior / "answers.json") if (prior / "answers.json").is_file() else {})}
    before = {lane["key"]: lane for lane in read(prior / "facts.json")["lanes"]}
    carried: dict[str, Record] = {}
    for lane in lanes:
        key = lane["key"]
        named = answered.get(f"{key}:named")
        same = before.get(key, {})
        if named and named["value"] is True and same.get("updated") == lane["updated"] and same.get("state") == lane["state"]:
            carried[f"{key}:named"] = {"value": True, "evidence": f"cycle {prior.name}: {named['evidence']}"}
            carried[f"{key}:issue"] = answered[f"{key}:issue"]
    return carried


def lane_questions(lane: Record, repository: Record, carried: dict[str, Record]) -> list[Question]:
    key, state, presence, workflow = lane["key"], lane["state"], lane["presence"], lane["workflow"]
    subject = f"{lane['repository']} {lane['checkout']} {key} ({workflow}, {state}, step {lane['step']})"
    asked: list[Question] = []

    def ask(name: str, kind: str, text: str, options: list[str] | None = None, when: dict[str, JsonValue] | None = None) -> None:
        question: Question = {"id": f"{key}:{name}", "subject": subject, "type": kind, "ask": text}
        if options:
            question["options"] = options
        if when:
            question["when"] = when
        asked.append(question)

    def planning(when: dict[str, JsonValue] | None = None) -> None:
        if f"{key}:named" in carried:
            return
        ask("issue", "locator", "Give the URL of the owning GitHub issue of this run's task.", when=when)
        ask("named", "bool", "Does the owning issue have a comment that names this run ID?", when=when)

    def reviewer() -> None:
        idle = [chat["chat"] for chat in repository["chats"] if chat["state"] == "idle" and chat["chat"] != lane["holder"]]
        ask("reviewer", "enum", "Which listed idle chat of the project uses the reviewer model that the repository's standing rules name? Answer new when none does.", idle + ["new"])
        ask("model", "text", "Give the reviewer model that the repository's standing rules name.", when={"question": f"{key}:reviewer", "value": "new"})

    if workflow == MAINTENANCE:
        if state in SETTLED | {"failed"}:
            planning()
        return asked
    if presence == "busy" or state == "review_running":
        return asked
    if state == "blocked":
        ask("pause", "bool", "Does the block record the owner's instruction to pause this run?")
        if workflow in RESEARCH and presence == "idle":
            return asked
        ask("resolved", "bool", "Is the prerequisite that the block names available now?", when={"question": f"{key}:pause", "value": False})
        ask("owner", "enum", "Who must act to make the prerequisite available?", list(ROUTES), when={"question": f"{key}:resolved", "value": False})
        ask("operation", "text", "Name the exact operation that makes the prerequisite available.", when={"question": f"{key}:resolved", "value": False})
        return asked
    if state in {"review_pending", "review_failed"} and presence != "idle":
        reviewer()
        return asked
    if state in {"paused", "review_issued", "stalled"} and presence != "idle":
        if workflow == "review":
            reviewer()
        elif presence == "absent":
            ask("current", "bool", "Is this run still the current work of its task, not superseded, retired or abandoned by its owning issue or tasks.md?")
            planning({"question": f"{key}:current", "value": False})
        return asked
    if state == "unsettled":
        planning()
    if state in {"retired_workflow", "exhausted"} and not (repository["allocation"] == "ready" and not repository["started"]):
        planning()
    return asked


def write_questions(lanes: list[Record]) -> list[Question]:
    candidates: dict[tuple[str, str], list[Record]] = {}
    for lane in lanes:
        if lane["run_id"] and lane["workflow"] != MAINTENANCE and lane["state"] not in SETTLED | {"review_running"}:
            candidates.setdefault((lane["repository"], lane["checkout"]), []).append(lane)
    return [
        {"id": f"{lane['key']}:writes", "subject": f"{lane['repository']} {lane['checkout']} {lane['key']} ({lane['workflow']}, {lane['state']}, step {lane['step']}, holder {lane['presence']})", "type": "text",
         "ask": "List the repository paths that this run's current operation (busy holder) or next operation writes, separated by commas."}
        for group in candidates.values() if len(group) > 1 and any(lane["presence"] != "busy" for lane in group) for lane in group
    ]


def repository_questions(name: str, repository: Record, lanes: list[Record]) -> list[Question]:
    if repository["allocation"] != "not_ready" or repository["held"] or not repository["issue"]:
        return []
    issue = issue_slug(repository["issue"])
    if any(lane["repository"] == name and lane["work_unit"] == f"{issue}:not-ready-allocation-remediation" for lane in lanes):
        return []
    subject = f"{name} allocation not_ready for {issue}: {repository['reason']}"
    return [
        {"id": f"{name}:remediation", "subject": subject, "type": "enum", "options": REMEDIATION,
         "ask": f"What did the last completed run of {issue}:not-ready-allocation-remediation deliver? Answer none when no such run completed."},
        {"id": f"{name}:remediation-run", "subject": subject, "type": "locator",
         "ask": "Give the run ID of that completed remediation run.", "when": {"question": f"{name}:remediation", "value": "repair-verified"}},
        {"id": f"{name}:remediation-owner", "subject": subject, "type": "text",
         "ask": "Name the retained owner that the run's diagnosis.json records.", "when": {"question": f"{name}:remediation", "value": "diagnosis-completed"}},
    ]


def render(questions: list[Question]) -> str:
    rows = []
    for question in questions:
        options = f" One of: {', '.join(question['options'])}." if question.get("options") else ""
        when = question.get("when")
        condition = f" Answer only when {when['question']} is {json.dumps(when['value'])}." if when else ""
        rows.append(f"- `{question['id']}` ({question['type']}) {question['subject']}: {question['ask']}{options}{condition}")
    return "\n".join(rows)


def collect(run: Path) -> None:
    observed = facts(run)
    carried = carried_answers(run, observed["lanes"])
    questions: list[Question] = []
    for lane in observed["lanes"]:
        questions += lane_questions(lane, observed["repositories"][lane["repository"]], carried)
    questions += write_questions(observed["lanes"])
    for name, repository in observed["repositories"].items():
        questions += repository_questions(name, repository, observed["lanes"])
    (run / "facts.json").write_text(json.dumps(observed, indent=1))
    (run / "questions.json").write_text(json.dumps(questions, indent=1))
    (run / "carried.json").write_text(json.dumps(carried, indent=1))
    print(json.dumps({"ask": "yes" if questions else "no", "asked": len(questions), "carried": len(carried), "capacity": observed["capacity"], "questionnaire": render(questions)}))


def applies(question: Question, answers: dict[str, Record]) -> bool:
    when = question.get("when")
    if not when:
        return True
    prior = answers.get(str(when["question"]))
    return prior is not None and prior.get("value") == when["value"]


def check_answers(run: Path) -> None:
    questions: list[Question] = read(run / "questions.json")
    answers: dict[str, Record] = read(run / "answers.json")
    known = {question["id"] for question in questions}
    errors = [f"{name} answers no question of this cycle" for name in answers if name not in known]
    for question in questions:
        answer = answers.get(question["id"])
        if not applies(question, answers):
            if answer is not None:
                errors.append(f"{question['id']} applies only when {question['when']['question']} is {json.dumps(question['when']['value'])}")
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
        if kind in {"locator", "text"} and (not isinstance(value, str) or not value.strip()):
            errors.append(f"{question['id']} needs a nonempty {kind}")
    if errors:
        raise SystemExit("\n".join(errors))
    print(json.dumps({"answered": len(answers)}))


def value(answers: dict[str, Record], key: str, name: str) -> JsonValue:
    return answers[f"{key}:{name}"]["value"]


def evidence(answers: dict[str, Record], key: str, name: str) -> str:
    return str(answers[f"{key}:{name}"]["evidence"])


def worker(checkout: str, *command: str) -> str:
    return f"{PULL} && cd ~/repo/{shlex.quote(checkout)} && {shlex.join(command)}"


def comment(issue: str, body: str) -> str:
    return shlex.join(["gh", "issue", "comment", issue, "--body", body])


ROUTES = {
    "environment": "the disk-repair owner: name the operation, its required and available bytes and the failure in the existing disk-repair run or the shared environment issue",
    "planning": "the planning authority: comment on the owning issue of the run's task",
    "installation": "the installation owner: comment on its existing installation issue, or open one in the repository that owns the tool",
    "source-authority": "the source authority: comment on the owning issue with the primary source locator",
    "review-consumer": "the original consumer of the review receipt: give the receipt to its native consuming run",
    "upstream": "the upstream project: comment on its existing issue, or open one",
}


def routed_before(run: Path) -> dict[str, Record]:
    history = sorted((path for path in run.parent.glob("*/plan.json") if path.parent != run), key=lambda path: path.stat().st_mtime_ns, reverse=True)
    routed: dict[str, Record] = {}
    for path in history:
        done = read(path.parent / "work.json") if (path.parent / "work.json").is_file() else {}
        for key, decision in read(path)["decisions"].items():
            result = done.get(key)
            if decision.get("route") and isinstance(result, dict) and result.get("outcome") == "done":
                routed.setdefault(key, {"updated": decision["updated"], "evidence": result["evidence"]})
    return routed


def lane_need(lane: Record, answers: dict[str, Record], repository: Record, cycle: str, maintenance_free: bool, routed: dict[str, Record]) -> Need:
    key, state, presence, workflow = lane["key"], lane["state"], lane["presence"], lane["workflow"]
    run, checkout, holder = lane["run_id"], lane["checkout"], lane["holder"]
    need: Need = {"key": key, "repository": lane["repository"], "checkout": checkout, "run_id": run, "state": state, "updated": lane["updated"]}

    def route() -> Need:
        prior = routed.get(key)
        if prior and prior["updated"] == lane["updated"]:
            return wait("dependency", f"routed in an earlier cycle: {prior['evidence']}")
        owner, operation = str(value(answers, key, "owner")), str(value(answers, key, "operation"))
        subject = f"blocked run {run} in {lane['repository']} {checkout}" if run else f"refused start {lane['work_unit']} in {lane['repository']}"
        work = f"Route the prerequisite of {subject} to {ROUTES[owner]}. Operation: {operation}. Reading: {evidence(answers, key, 'owner')}. Do not clear the block and send nothing to its holder. Record the locator of the routing comment, issue or run as evidence."
        return {**need, "kind": "work", "work": work, "route": owner}

    def wait(kind: str, detail: str) -> Need:
        return {**need, "kind": "wait", "wait": {"kind": kind, "evidence": detail}}

    def send(pick: str, line: str, chat: str = "", exclude: tuple[str, ...] = ()) -> Need:
        return {**need, "kind": "send", "pick": pick, "chat": chat or (holder if pick == "holder" else ""), "line": line, "exclude": list(exclude)}

    def resume(chat: str = "@CHAT@") -> str:
        return worker(checkout, "speckit-flow", "next", run, "--holder", chat)

    def planning(reason: str) -> Need:
        if value(answers, key, "named"):
            return wait("planning", evidence(answers, key, "named"))
        return {**need, "kind": "comment", "command": comment(str(value(answers, key, "issue")), reason)}

    def review_start() -> Need:
        chosen = value(answers, key, "reviewer")
        directory = lane["request"]
        line = worker(checkout, "speckit-flow", "start", "--workflow", "review", "--holder", "@CHAT@", "--request", directory, f"review:{directory}")
        if chosen == "new":
            plain = worker(checkout, "speckit-flow", "start", "--workflow", "review", "--request", directory, f"review:{directory}")
            return {**need, "kind": "new", "model": str(value(answers, key, "model")), "line": plain, "capacity": True}
        return send("chosen", line, str(chosen))

    if workflow == MAINTENANCE:
        if state in SETTLED | {"failed"}:
            return planning(f"Maintenance run {run} (disk-repair) in {lane['repository']} {checkout} is {state} at step {lane['step']}. The environment owner retires it or names its successor; the daily disk pass does not resume it.")
        if state == "blocked" and run and presence == "idle" and maintenance_free:
            return {**need, "kind": "recover", "pick": "holder", "chat": holder}
        return wait("maintenance", f"disk-repair {state} at {lane['step']} is owned by the maintenance owner")
    if state == "review_running":
        return wait("review_running", f"review run open for {lane['request']}")
    if presence == "busy":
        return wait("active_writer", f"holder {holder} is busy")
    if state == "blocked":
        if not run:
            if value(answers, key, "pause"):
                return wait("owner_pause", evidence(answers, key, "pause"))
            if value(answers, key, "resolved"):
                return wait("allocation", f"the refused start's prerequisite is available ({evidence(answers, key, 'resolved')}); the allocator starts it")
            return route()
        if value(answers, key, "pause"):
            return wait("owner_pause", evidence(answers, key, "pause"))
        if workflow in RESEARCH and presence == "idle":
            return {**need, "kind": "recover", "pick": "holder", "chat": holder}
        if value(answers, key, "resolved"):
            proof = evidence(answers, key, "resolved")
            retest = "The prerequisite that the block names is available: " + proof + ". Recheck the original blocked operation. Record speckit-flow unblock " + run + " only with its successful evidence."
            line = resume() + " && printf '%s\\n' " + shlex.quote(retest)
            return send("holder" if presence == "idle" else "idle", line)
        return route()
    if state in {"review_pending", "review_failed"}:
        if presence == "idle":
            return send("holder", resume(holder))
        return review_start()
    if state in {"paused", "review_issued", "stalled"}:
        if presence == "idle":
            if workflow in RESEARCH or state == "stalled":
                return {**need, "kind": "recover", "pick": "holder", "chat": holder}
            return send("holder", resume(holder))
        if workflow == "review":
            chosen = value(answers, key, "reviewer")
            if chosen == "new":
                return {**need, "kind": "new", "model": str(value(answers, key, "model")), "line": worker(checkout, "speckit-flow", "next", run), "capacity": True}
            return send("chosen", resume(), str(chosen))
        if presence == "absent":
            if value(answers, key, "current"):
                return send("idle", resume())
            return planning(f"Run {run} ({workflow}, {state}) in {lane['repository']} {checkout} is held by {holder}, which is no longer a chat of the project, and is not the current work of its task: {evidence(answers, key, 'current')}. The feature's planning authority supersedes or retires it.")
        if lane["fresh"] and not repository["busy"]:
            return send("idle", resume())
        return wait("allocation", f"no one holds {run}; allocations.json is {repository['allocation']}: {repository['reason']}")
    if state == "failed":
        line = worker(checkout, "speckit-flow", "resume", run)
        return send("holder" if presence == "idle" else "idle", line)
    if state == "unsettled":
        return planning(f"Proof run {run} ended at proposition-not-settled-failure. Its proposition does not change, and the task gets no other proof run on its present plan revision. The feature's planning authority approves a new plan revision that puts the child propositions of decomposition.json ahead of the task, or removes the task. Attempts: {checkout}/.specify/workflows/runs/{run}/attempts.md; decomposition, when the run reduced P: {checkout}/.specify/workflows/runs/{run}/decomposition.json.")
    if state in {"retired_workflow", "exhausted"}:
        if repository["allocation"] == "ready" and not repository["started"]:
            return wait("repository_start", "allocations.json is ready; the repository start supersedes the task")
        return planning(f"Run {run} ({workflow}) is {state} and allocations.json of cycle {cycle} is {repository['allocation']}: {repository['reason']}. The feature's planning authority names the successor of its task, decomposes it, or removes it. Nothing starts for this task until that plan revision exists or its allocation is ready.")
    raise SystemExit(f"No decision for lane state {state} of {key}")


def repository_need(name: str, repository: Record, answers: dict[str, Record], lanes: list[Record], run: Path, order: int) -> Need | None:
    need: Need = {"key": f"repository:{name}", "repository": name, "checkout": ".", "run_id": None, "state": str(repository["allocation"]), "order": order}
    allocation = repository["allocation"]
    if not repository["chats"]:
        return None
    if allocation == "tree_error":
        work = f"Repair the issue tree of {name} on this host. Read the diagnostic with `itree next {name} --json`, follow `itree help maintenance` and `itree triage {name}` with its ledger comment, check each intended parent live, and verify parent and milestone after each change. Send nothing to a chat. Record a fresh successful `itree next {name} --json` and a doctor result with no errors as evidence."
        return {**need, "kind": "work", "work": work}
    if allocation == "no_index":
        return {**need, "kind": "send", "pick": "idle", "line": f"{PULL} && cd ~/repo && speckit-flow lanes", "exclude": []}
    if allocation == "ready" and not repository["started"]:
        snapshot = run / "openmath-lanes.json"
        return {**need, "kind": "start", "pick": "idle", "capacity": True,
                "command": f"line=\"$(speckit-flow allocate --lanes {shlex.quote(str(snapshot))} {name} --holder @CHAT@)\" && openmath-status say --if-idle --json {project(name)}/@CHAT@ \"$line\"", "exclude": []}
    if f"{name}:remediation" not in answers:
        return None
    issue = issue_slug(str(repository["issue"]))
    assignment = f"{issue}:not-ready-allocation-remediation"
    intake = f"Allocation refusal from {run.name}: {repository['reason']}. Record this refusal and the ordinary allocation stage as intake evidence; the next ordinary cycle re-evaluates after repair."
    outcome = value(answers, name, "remediation")
    if outcome == "diagnosis-completed":
        return {**need, "kind": "wait", "wait": {"kind": "dependency", "evidence": f"diagnosis-only remediation; retained owner {value(answers, name, 'remediation-owner')}; refusal: {intake}"}}
    if outcome == "repair-verified":
        prior = str(value(answers, name, "remediation-run"))
        retained = f"Retained completion evidence: .specify/workflows/runs/{prior}/delivery.json. The original cycle and reason remain the original allocation record."
        line = f"{PULL} && cd ~/repo && {shlex.join(['speckit-flow', 'start', '--workflow', 'owner-sdd', '--holder', '@CHAT@', assignment + ':' + prior])} && printf '%s\\n' {shlex.quote(intake)} {shlex.quote(retained)}"
    else:
        line = f"{PULL} && cd ~/repo && {shlex.join(['speckit-flow', 'start', '--workflow', 'owner-sdd', '--holder', '@CHAT@', assignment])} && printf '%s\\n' {shlex.quote(intake)}"
    return {**need, "kind": "send", "pick": "idle", "line": line, "capacity": True, "exclude": []}


def served_ago(run: Path) -> tuple[dict[str, int], int]:
    history = sorted((path for path in run.parent.glob("*/plan.json") if path.parent != run), key=lambda path: path.stat().st_mtime_ns, reverse=True)
    served: dict[str, int] = {}
    for age, path in enumerate(history):
        for key, decision in read(path)["decisions"].items():
            if decision["kind"] in SERVED and decision.get("chat") or decision["kind"] == "new" and decision.get("command"):
                served.setdefault(key, age)
    return served, len(history)


def assign(needs: list[Need], observed: Record, reserved: set[str], served: tuple[dict[str, int], int]) -> dict[str, Need]:
    agents = set(observed["agents"])
    room = AGENT_CEILING - len(agents)
    used = set(reserved)
    decided: dict[str, Need] = {}
    chatting = [need for need in needs if need["kind"] in {"send", "recover", "start", "new"}]
    for need in needs:
        if need not in chatting:
            decided[need["key"]] = need
    ages, never = served
    writing: dict[tuple[str, str], list[tuple[str, set[str]]]] = {}
    for need in needs:
        if need.get("wait", {}).get("kind") == "active_writer" and need["writes"]:
            writing.setdefault((need["repository"], need["checkout"]), []).append((need["key"], set(need["writes"])))
    for need in sorted(chatting, key=lambda need: (-ages.get(need["key"], never), need.get("pick") != "holder", need["order"])):
        name = need["repository"]
        chats = observed["repositories"][name]["chats"]

        def wait(kind: str, detail: str) -> None:
            decided[need["key"]] = {**need, "kind": "wait", "wait": {"kind": kind, "evidence": detail}}

        def hold(kind: str, detail: str) -> None:
            wait(kind, detail)
            if need.get("pick") in {"holder", "chosen"}:
                used.add(f"{project(name)}/{need['chat']}")
            writing.setdefault(block, []).append((need["key"], writes))

        if observed["limited"]:
            wait("quota", "a provider usage meter is at 100 percent")
            continue
        if need.get("capacity") and observed["capacity"] == "full":
            wait("capacity", f"capacity is full with {len(agents)} agents")
            continue
        block = (name, need["checkout"])
        writes = set(need.get("writes", []))
        peers = [peer for peer, paths in writing.get(block, []) if writes & paths]
        if peers:
            hold("writer", f"{peers[0]} in the same checkout writes {sorted(writes & dict(writing[block])[peers[0]])} this cycle")
            continue
        if need["kind"] == "new":
            if room <= 0:
                wait("agents", f"{len(agents)} agents run on the VM")
                continue
            room -= 1
            writing.setdefault(block, []).append((need["key"], writes))
            decided[need["key"]] = {**need, "command": shlex.join(["openmath-status", "new", project(name), "--model", need["model"], "--text", need["line"]])}
            continue
        if need["pick"] in {"holder", "chosen"}:
            candidates = [need["chat"]]
        else:
            candidates = [chat["chat"] for chat in chats if chat["state"] == "idle" and chat["chat"] not in need.get("exclude", [])]
        free = [chat for chat in candidates if f"{project(name)}/{chat}" not in used]
        if not free:
            hold("chat_used" if candidates else "no_chat", f"no idle chat free of older lanes among {candidates or 'the project chats'}")
            continue
        fitting = [chat for chat in free if f"{project(name)}/{chat}" in agents or room > 0]
        if not fitting:
            wait("agents", f"{len(agents)} agents run on the VM and {free} have none")
            continue
        chat = fitting[0]
        target = f"{project(name)}/{chat}"
        if target not in agents:
            room -= 1
            agents.add(target)
        used.add(target)
        writing.setdefault(block, []).append((need["key"], writes))
        queued = next((row["queued"] for row in chats if row["chat"] == chat), [])
        withdraw = [shlex.join(["openmath-status", "queue", "withdraw", target, str(message)]) for message in queued]
        if need["kind"] == "recover":
            decided[need["key"]] = {**need, "chat": chat, "withdraw": withdraw}
            continue
        if need["kind"] == "start":
            command = need["command"].replace("@CHAT@", chat)
        else:
            command = shlex.join(["openmath-status", "say", "--if-idle", "--json", target, need["line"].replace("@CHAT@", chat)])
        decided[need["key"]] = {**need, "chat": chat, "command": " && ".join([*withdraw, command])}
    return decided


def decide(run: Path, maintenance_result: str) -> None:
    observed = read(run / "facts.json")
    answers: dict[str, Record] = {**read(run / "carried.json"), **(read(run / "answers.json") if (run / "answers.json").is_file() else {})}
    maintenance = read(run / "maintenance.json") if (run / "maintenance.json").is_file() else {}
    active_repair = any(lane["workflow"] == MAINTENANCE and lane["state"] in {"paused", "running", "review_pending", "review_running", "review_issued"} for lane in observed["lanes"])
    maintenance_free = maintenance_result == "none" and not active_repair
    needs: list[Need] = []
    routed = routed_before(run)
    for order, lane in enumerate(observed["lanes"]):
        need = lane_need(lane, answers, observed["repositories"][lane["repository"]], run.name, maintenance_free, routed)
        written = answers.get(f"{lane['key']}:writes")
        paths = sorted({path.strip() for path in str(written["value"]).split(",") if path.strip()}) if written else []
        needs.append({**need, "order": order, "writes": paths})
    for order, (name, repository) in enumerate(observed["repositories"].items(), start=len(needs)):
        need = repository_need(name, repository, answers, observed["lanes"], run, order)
        if need:
            needs.append(need)
    reserved = {str(maintenance["chat"])} if maintenance.get("chat") else set()
    decided = assign(needs, observed, reserved, served_ago(run))
    commands = [{"id": key, "command": need["command"]} for key, need in decided.items() if need.get("command")]
    work = [{"id": key, "work": need["work"]} for key, need in decided.items() if need["kind"] == "work"]
    recover = [key for key, need in decided.items() if need["kind"] == "recover"]
    plan = {"decisions": decided, "commands": commands, "work": work, "recover": recover,
            "used": sorted({f"{project(need['repository'])}/{need['chat']}" for need in decided.values() if need.get("chat") and need["kind"] in {"send", "recover", "start"}})}
    (run / "plan.json").write_text(json.dumps(plan, indent=1))
    script = ["set -u", f"cd {shlex.quote(str(Path.cwd()))}", f"mkdir -p {shlex.quote(str(run / 'receipts'))}"]
    for row in commands:
        receipt = shlex.quote(str(run / "receipts" / (row["id"].replace("/", "_").replace(":", "_") + ".json")))
        script.append(f"[ \"$(cat {receipt}.exit 2>/dev/null)\" = 0 ] || {{ ( {row['command']} ) > {receipt}.out 2> {receipt}.err; printf '%s\\n' \"$?\" > {receipt}.exit; }}")
    (run / "actions.sh").write_text("\n".join(script) + "\n")
    listing = "\n".join(f"- `{row['id']}`: `{row['command']}`" for row in commands) or "- none"
    tasks = "\n".join(f"- `{row['id']}`: {row['work']}" for row in work) or "- none"
    print(json.dumps({"commands": len(commands), "work": len(work), "recover": len(recover), "acts": "yes" if commands or work else "no",
                      "decisions": len(decided), "listing": listing, "tasks": tasks}))


def check_receipts(run: Path) -> None:
    plan = read(run / "plan.json")
    errors = []
    sent = []
    failed = []
    for row in plan["commands"]:
        receipt = run / "receipts" / (row["id"].replace("/", "_").replace(":", "_") + ".json")
        exit_file = Path(str(receipt) + ".exit")
        if not exit_file.is_file():
            errors.append(f"{row['id']} has no recorded exit status; run actions.sh")
            continue
        status = exit_file.read_text().strip()
        if status not in {"0", "3"}:
            failed.append({"id": row["id"], "exit": int(status), "error": Path(str(receipt) + ".err").read_text().strip()})
            continue
        sent.append({"id": row["id"], "exit": int(status)})
    done = read(run / "work.json") if plan["work"] else {}
    for row in plan["work"]:
        result = done.get(row["id"])
        if not isinstance(result, dict) or result.get("outcome") not in {"done", "obstacle"} or not str(result.get("evidence", "")).strip():
            errors.append(f"{row['id']} needs work.json with outcome done or obstacle and its evidence")
    if errors:
        raise SystemExit("\n".join(errors))
    print(json.dumps({"executed": sent, "failed": failed, "work": len(plan["work"])}))


def main(argv: list[str]) -> None:
    operation, run = argv[0], Path(argv[1])
    if operation == "collect":
        collect(run)
    elif operation == "answers":
        check_answers(run)
    elif operation == "decide":
        decide(run, argv[2])
    elif operation == "receipts":
        check_receipts(run)
    else:
        raise SystemExit(f"Unknown operation {operation}")


if __name__ == "__main__":
    main(sys.argv[1:])
