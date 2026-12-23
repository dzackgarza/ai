#!/usr/bin/env python3
from __future__ import annotations

import hashlib
import json
import os
import re
import shlex
import subprocess
import sys
import tempfile
import time
from collections.abc import Callable
from dataclasses import dataclass
from enum import StrEnum
from pathlib import Path
from typing import assert_never

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "scripts"))
from commission_digest import commission_digest

TARGET = "dzackgarza/chat-on-steroids"
RUNS = Path(".specify/workflows/runs")
TIMING = "records/timing"
DEFINITIONS = "spec-kit/workflows/"
TASK_ROUTES = {"feature", "revise", "plan", "checklist", "tasks", "analyze"}
UNIT = re.compile(r"### Unit (\S+): (.+)")
MILESTONE = re.compile(r"## Milestone (\S+): (.+)")
MILESTONE_FIELDS = ("Deliverable", "Inspect", "Acceptance")
BUDGET = re.compile(r"Budget: (\d+(?:\.\d+)?)h")
UNIT_HOURS = 4
MILESTONE_HOURS = 48
BINDING_FIELDS = {"feature", "base_sha", "returned", "budget"}
BOX = re.compile(r"- \[([ xX])\] \**(T\d+[a-z]?)\b")
END = "<!-- itree-task-document:v1:end -->"
ORDER = re.compile(r"^([ \t]+order = )(\d+)$", re.MULTILINE)


class PlanWorkflow(StrEnum):
    OWNER = "owner-sdd"
    DECOMPOSE = "decompose"


class Operation(StrEnum):
    GUARD_COMMIT = "guard-commit"
    GUARD_PUSH = "guard-push"
    BIND = "bind"
    ASSIGN = "assign"
    ADMIT = "admit-unit"
    VALIDATE = "validate-tasks"
    PREPARE = "prepare-focused"
    STAGE_UNIT = "stage-unit"
    COMMIT = "commit"
    PUSH = "push"
    GUARD_COMMISSION = "guard-commission"


def git(*args: str, input: str | None = None) -> str:
    return subprocess.check_output(["git", *args], input=input, text=True).strip()


def remote_slug(url: str) -> str:
    match = re.fullmatch(
        r"(?:https?://(?:[^/@]+@)?github\.com/|ssh://(?:[^/@]+@)?github\.com/|[^/@]+@github\.com:)([\w.-]+/[\w.-]+?)(?:\.git)?/?",
        url.strip(),
    )
    return match[1].lower() if match else ""


def _destination_uncached() -> str | None:
    remotes = git("remote").splitlines()
    owned = [
        name
        for name in remotes
        if remote_slug(git("remote", "get-url", "--push", name)) == TARGET
    ]
    if owned:
        if len(owned) != 1:
            raise ValueError("Select the one owned push remote.")
        return owned[0]
    if (
        subprocess.run(
            ["git", "config", "--get", "--bool", "speckit.nativeGit"],
            capture_output=True,
            text=True,
        ).stdout.strip()
        == "true"
    ):
        owned = [
            name
            for name in remotes
            if remote_slug(git("remote", "get-url", "--push", name)).startswith(
                "dzackgarza/"
            )
        ]
        if len(owned) != 1:
            raise ValueError("Native Git requires exactly one owned push remote.")
        return owned[0]
    return None


_DESTINATION: str | None = None
_DESTINATION_KNOWN = False


def destination() -> str | None:
    global _DESTINATION, _DESTINATION_KNOWN
    if not _DESTINATION_KNOWN:
        _DESTINATION_KNOWN = True
        _DESTINATION = _destination_uncached()
    return _DESTINATION


def native_git_steps_in_text(text: str) -> bool:
    return bool(re.search(r'git-stage\.py"?\s+(?:commit|push)\b', text))


def require_native_main_preflight(run: str, attempted: str) -> None:
    branch = subprocess.run(
        ["git", "symbolic-ref", "--short", "HEAD"], capture_output=True, text=True
    ).stdout.strip()
    if branch == "main" or destination() is None:
        return
    frozen = RUNS / run / "workflow.yml"
    if not frozen.is_file():
        raise ValueError(
            f"Refused {attempted}: native-main preflight cannot verify the frozen graph of {run} (missing {frozen})."
        )
    if native_git_steps_in_text(frozen.read_text()):
        raise ValueError(
            f"Refused {attempted}: native-main preflight requires HEAD on main (found {branch or 'detached HEAD'})."
        )


IMPLEMENTATION_WORKFLOWS = {
    "owner-sdd",
    "writing",
    "source-transfer",
    "mathematical-monograph",
    "research-task",
    "workflow-design",
}
GUARDED_STEPS = {
    "owner-sdd": {"execute", "converge", "audit-contribution", "deliver"},
    "writing": {"write", "compare", "independent-review", "deliver"},
    "source-transfer": {"transfer", "compare-source", "independent-review", "deliver"},
    "mathematical-monograph": {
        "develop-subject",
        "check-monograph",
        "independent-review",
        "deliver",
    },
    "research-task": {
        "scout",
        "falsify",
        "solve-mathematical-task",
        "diagnose-attempt",
        "publish-mathematical-proof",
        "deliver-mathematical-obligations",
        "await-mathematical-delivery-review",
        "complete-mathematical-task",
        "execute-task",
        "await-result-review",
        "deliver-task",
        "await-delivery-review",
        "complete-task",
    },
    "workflow-design": {"implement", "bind", "evaluate", "reconsider"},
}


def normalized_identity(value: str) -> str:
    value = value.strip()
    match = re.fullmatch(
        r"(?:https://github\.com/)?([\w.-]+/[\w.-]+)(?:/issues/|#)([0-9]+)/?", value
    )
    if match:
        return f"{match[1].lower()}#{int(match[2])}"
    return value


def derived_issue(identity: str, feature: str | None) -> str | None:
    if re.fullmatch(r"[a-z0-9_.-]+/[a-z0-9_.-]+#[1-9][0-9]*", identity):
        return identity
    directory = feature or (
        identity if identity.startswith("specs/") and ":" not in identity else None
    )
    if directory:
        path = Path(directory) / "tasks.md"
        if path.is_file():
            match = re.search(
                r"github\.com/([\w.-]+/[\w.-]+)/issues/([1-9][0-9]*)",
                path.read_text()[:4000],
            )
            if match:
                return f"{match[1].lower()}#{int(match[2])}"
    return None


_ORIGIN_SLUG: str | None = None
_ORIGIN_SLUG_KNOWN = False


def origin_slug() -> str | None:
    global _ORIGIN_SLUG, _ORIGIN_SLUG_KNOWN
    if _ORIGIN_SLUG_KNOWN:
        return _ORIGIN_SLUG
    _ORIGIN_SLUG_KNOWN = True
    result = subprocess.run(
        ["git", "remote", "get-url", "origin"], capture_output=True, text=True
    )
    if result.returncode:
        return None
    _ORIGIN_SLUG = remote_slug(result.stdout)
    return _ORIGIN_SLUG


def sealed_commission(directory: Path) -> dict | None:
    if (directory / "invalidation.json").exists():
        return None
    path = directory / "commission.json"
    if not path.is_file():
        return None
    try:
        sealed = json.loads(path.read_text())
        commission = sealed["commission"]
        digest = commission_digest(commission)
        if digest != sealed["sha256"]:
            return None
    except (OSError, ValueError, KeyError, TypeError):
        return None
    return sealed


def commission_matches(
    commission: dict,
    *,
    workflow: str,
    identity: str,
    feature: str | None,
    tasks: tuple,
    run_id: str | None,
    derived: str | None,
    investigation_work_unit: str | None = None,
) -> bool:
    if (
        commission.get("repair_workflow") != workflow
        or commission.get("enforcement") != "pending"
    ):
        return False
    try:
        if Path(str(commission.get("checkout", ""))).resolve() != Path.cwd().resolve():
            return False
    except OSError:
        return False
    repository = str(commission.get("repository", "")).lower()
    expected_repository = derived.split("#", 1)[0] if derived else origin_slug()
    if expected_repository and repository != expected_repository:
        return False
    assignment = commission.get("assignment") or {}
    if feature and assignment.get("feature") and assignment["feature"] != feature:
        return False
    if tasks and assignment.get("tasks") and not set(tasks) <= set(assignment["tasks"]):
        return False
    delivery = commission.get("delivery") or {}
    remote = destination()
    if remote:
        if delivery.get("kind") != "native-main" or delivery.get("remote") != remote:
            return False
    elif (
        delivery.get("kind") != "existing-workflow-delivery"
        or delivery.get("workflow") != workflow
    ):
        return False
    if investigation_work_unit is not None and investigation_work_unit == identity:
        return True
    if derived and commission.get("issue") == derived:
        return True
    if (
        re.fullmatch(r"[a-z0-9_.-]+/[a-z0-9_.-]+#[1-9][0-9]*", identity)
        and commission.get("issue") == identity
    ):
        return True
    route = commission.get("route") or {}
    if route.get("kind") == "start":
        if route.get("workflow") and route["workflow"] != workflow:
            return False
        if route.get("work_unit") is not None and route.get("work_unit") in {
            value for value in (identity, derived, feature) if value
        }:
            return True
        if feature and route.get("feature") == feature:
            return True
    return bool(route.get("kind") == "next" and run_id and route.get("run") == run_id)


def commissioned_tasks(runs: Path, run_id: str | None, tasks: tuple) -> tuple:
    """Map tasks that a consumed, published decomposition introduced back to the commissioned tasks they replace."""
    if not run_id or not tasks or not (runs / run_id / "state.json").is_file():
        return tasks
    origin: dict[str, tuple] = {}
    consumed = (
        json.loads((runs / run_id / "state.json").read_text())
        .get("inputs", {})
        .get("decompositions", "")
    )
    for child_id in (value for value in consumed.split(",") if value):
        try:
            child = json.loads((runs / child_id / "state.json").read_text())
        except (OSError, ValueError):
            continue
        published = (
            (child.get("step_results", {}).get("git-commit-write-tasks") or {}).get(
                "output"
            )
            or {}
        ).get("data") or {}
        split = published.get("split") if "skipped" in published else published
        if (
            child.get("workflow_id") != "decompose"
            or child.get("status") != "completed"
            or child.get("inputs", {}).get("parent_run") != run_id
            or not split
            or not split.get("replacements")
        ):
            continue
        root = tuple(
            dict.fromkeys(
                item
                for task in child["inputs"].get("task_ids", "").split(",")
                if task
                for item in origin.get(task, (task,))
            )
        )
        for task in split["replacements"]:
            origin[task] = root
    return tuple(
        dict.fromkeys(item for task in tasks for item in origin.get(task, (task,)))
    )


def find_matching_commission(
    *,
    workflow: str,
    identity: str,
    feature: str | None,
    tasks: tuple,
    run_id: str | None,
    seal: Callable[[Path], dict | None] = sealed_commission,
) -> tuple[dict | None, list[str], list[str]]:
    derived = derived_issue(identity, feature)
    tasks = commissioned_tasks(RUNS, run_id, tasks)
    if not RUNS.is_dir():
        return None, [], []
    states = []
    for path in sorted(RUNS.glob("*/state.json")):
        try:
            states.append(json.loads(path.read_text()))
        except (OSError, ValueError):
            continue
    superseded = {state.get("inputs", {}).get("supersedes") for state in states}
    unsealed: list[str] = []
    occupied: list[str] = []
    matching: dict | None = None
    for state in states:
        if (
            state.get("workflow_id") != "systemic-investigation"
            or state.get("status") == "aborted"
            or state.get("run_id") in superseded
        ):
            continue
        candidate = state["run_id"]
        work_unit = normalized_identity(state.get("inputs", {}).get("work_unit", ""))
        sealed = seal(RUNS / candidate)
        if state.get("status") == "completed":
            repair = next(
                (item for item in states if item.get("run_id") == run_id), None
            )
            if (
                sealed is None
                or repair is None
                or repair.get("status") in {"completed", "aborted"}
                or run_id in superseded
            ):
                continue
            admitted = any(
                result.get("status") == "completed"
                and ((result.get("output") or {}).get("data") or {}).get(
                    "commission_sha256"
                )
                == sealed["sha256"]
                for result in repair.get("step_results", {}).values()
            )
            if not admitted:
                continue
        commission = sealed["commission"] if sealed else {}
        route = commission.get("route") or {}
        keys = {value for value in (identity, derived, feature) if value}
        if (
            work_unit in keys
            or commission.get("issue") in keys
            or route.get("work_unit") in keys
            or (run_id and route.get("run") == run_id)
        ):
            (occupied if sealed else unsealed).append(candidate)
        if (
            matching is None
            and sealed is not None
            and commission_matches(
                commission,
                workflow=workflow,
                identity=identity,
                feature=feature,
                tasks=tasks,
                run_id=run_id,
                derived=derived,
                investigation_work_unit=work_unit,
            )
        ):
            matching = sealed
    return matching, unsealed, occupied


def require_commission(
    *,
    workflow: str,
    identity: str,
    feature: str | None,
    tasks: tuple,
    run_id: str | None,
    attempted: str,
    seal: Callable[[Path], dict | None] = sealed_commission,
) -> dict:
    sealed, unsealed, occupied = find_matching_commission(
        workflow=workflow,
        identity=identity,
        feature=feature,
        tasks=tasks,
        run_id=run_id,
        seal=seal,
    )
    if sealed is None:
        derived = derived_issue(identity, feature)
        if unsealed:
            route = f"speckit-flow next {unsealed[0]}"
        elif occupied:
            route = f"speckit-flow start --workflow systemic-investigation {identity}"
        else:
            route = f"speckit-flow start --workflow systemic-investigation {derived or identity}"
        raise ValueError(
            f"Refused {attempted}: no matching valid commission admits {workflow} for {identity}. Continue with {route}."
        )
    return sealed


def run_context(run: str, state: dict) -> tuple[str, str, str | None, tuple]:
    inputs = state.get("inputs", {})
    identity = normalized_identity(inputs.get("work_unit", ""))
    binding: dict = {}
    binding_path = RUNS / run / "binding.json"
    if binding_path.is_file():
        binding = json.loads(binding_path.read_text())
    feature = (
        inputs.get("feature_directory")
        or binding.get("feature")
        or (identity.split(":", 1)[0] if identity.startswith("specs/") else None)
    )
    tasks = tuple(
        value for value in (inputs.get("task_ids") or "").split(",") if value
    ) or tuple(binding.get("tasks") or ())
    return state.get("workflow_id", ""), identity, feature, tasks


def guard_commission() -> None:
    run = os.environ.get("SPECKIT_GIT_RUN", "")
    if not re.fullmatch(r"[a-f0-9-]+", run):
        raise ValueError("Commission guard requires the current native run.")
    state = json.loads((RUNS / run / "state.json").read_text())
    workflow, identity, feature, tasks = run_context(run, state)
    if workflow not in IMPLEMENTATION_WORKFLOWS:
        print(
            json.dumps(
                {
                    "commission_sha256": None,
                    "workflow": workflow,
                    "skipped": "workflow is outside the commission predicate",
                }
            )
        )
        return
    if workflow == "writing":
        choice = (
            state.get("step_results", {})
            .get("intake", {})
            .get("output", {})
            .get("choice")
        )
        if choice == "review":
            print(
                json.dumps(
                    {
                        "commission_sha256": None,
                        "workflow": workflow,
                        "skipped": "findings-only review route",
                    }
                )
            )
            return
    sealed = require_commission(
        workflow=workflow,
        identity=identity,
        feature=feature,
        tasks=tasks,
        run_id=run,
        attempted=f"native transition {os.environ.get('SPECKIT_GIT_STEP', workflow)} in run {run}",
    )
    print(json.dumps({"commission_sha256": sealed["sha256"], "workflow": workflow}))


def active_stage(operation: str) -> tuple[str, str]:
    run = os.environ.get("SPECKIT_GIT_RUN", "")
    step = os.environ.get("SPECKIT_GIT_STEP", "")
    if not re.fullmatch(r"[a-f0-9-]+", run) or not step.startswith(f"git-{operation}-"):
        raise ValueError(
            "Use the current native Spec Kit workflow stage, not raw git or a trivial declaration."
        )
    state = json.loads((RUNS / run / "state.json").read_text())
    current = state.get("current_step_id", "")
    if (
        state.get("run_id") != run
        or state.get("workflow_id")
        not in {
            "owner-sdd",
            "writing",
            "source-transfer",
            "mathematical-monograph",
            "decompose",
            "workflow-design",
        }
        or state.get("status") != "running"
        or step not in current.split(":")
    ):
        raise ValueError(
            f"Native workflow {run} is not executing {step}; its state is {state.get('status')} at {current}."
        )
    return run, current


def units(text: str) -> list[dict]:
    found: list[dict] = []
    members: list[list[str]] = []
    for line in text.splitlines():
        heading = UNIT.fullmatch(line)
        if heading:
            tasks = [task.strip() for task in heading[2].split(",")]
            if any(unit["unit"] == heading[1] for unit in found):
                raise ValueError(f"Repeated unit {heading[1]}")
            found.append({"unit": heading[1], "tasks": tasks, "paths": []})
            members.append([])
        elif box := BOX.match(line):
            if not found:
                raise ValueError(f"{box[2]} has no unit heading")
            members[-1].append(box[2])
        elif found and line.startswith("Paths:") and not found[-1]["paths"]:
            found[-1]["paths"] = [
                path.strip()
                for path in line.removeprefix("Paths:").split(",")
                if path.strip()
            ]
        elif found and line.startswith("Focused preparation:"):
            if "preparation" in found[-1]:
                raise ValueError(
                    "Declare one focused preparation recipe per planned unit."
                )
            found[-1]["preparation"] = line.removeprefix("Focused preparation:").strip()
    for unit, boxes in zip(found, members):
        if boxes != unit["tasks"] or not unit["paths"]:
            raise ValueError(
                f"Check paths and task membership in unit {unit['unit']} {unit['tasks']}, found {boxes}"
            )
    return found


def milestones(text: str) -> list[dict]:
    found: list[dict] = []
    loose: list[str] = []
    unit = None
    for line in text.splitlines():
        if heading := MILESTONE.fullmatch(line):
            if any(entry["milestone"] == heading[1] for entry in found):
                raise ValueError(f"Repeated milestone {heading[1]}")
            found.append({"milestone": heading[1], "name": heading[2], "budgets": {}})
            unit = None
        elif heading := UNIT.fullmatch(line):
            unit = heading[1]
            if found:
                found[-1]["budgets"][unit] = 0.0
            else:
                loose.append(unit)
        elif not found:
            continue
        elif unit is None:
            field, _, value = line.partition(":")
            if field in MILESTONE_FIELDS and value.strip():
                found[-1][field.lower()] = value.strip()
        elif budget := BUDGET.fullmatch(line):
            found[-1]["budgets"][unit] = float(budget[1])
    if found and loose:
        raise ValueError(
            f"Units {', '.join(loose)} are in no milestone. Put each unit below the heading of its milestone."
        )
    for milestone in found:
        name, budgets = milestone["milestone"], milestone["budgets"]
        missing = [field for field in MILESTONE_FIELDS if field.lower() not in milestone]
        if missing:
            raise ValueError(f"Milestone {name} does not declare {', '.join(missing)}.")
        if not budgets:
            raise ValueError(f"Milestone {name} has no unit.")
        for member, hours in budgets.items():
            if not 0 < hours <= UNIT_HOURS:
                raise ValueError(
                    f"Unit {member} needs a line `Budget: <hours>h` of at most {UNIT_HOURS}h of continuous work. "
                    "Divide a larger unit into units that each land alone."
                )
        if sum(budgets.values()) > MILESTONE_HOURS:
            raise ValueError(
                f"Milestone {name} plans {sum(budgets.values()):g}h; a milestone holds at most {MILESTONE_HOURS}h of "
                "continuous work. Divide it into milestones that each deliver a result that a person can inspect."
            )
    return found


def unit_milestone(text: str, unit: str) -> dict | None:
    return next((entry for entry in milestones(text) if unit in entry["budgets"]), None)


def check_milestones(path: str, revision: str) -> None:
    text = Path(path).read_text() if revision == "worktree" else git("show", f"{revision}:{path}")
    landed = git("show", f"HEAD:{path}") if git("ls-tree", "HEAD", "--", path) else None
    try:
        declared = milestones(text)
    except ValueError as error:
        raise ValueError(f"{path}: {error}") from error
    if not declared and units(text) and (
        landed is None or any(map(MILESTONE.fullmatch, landed.splitlines()))
    ):
        raise ValueError(
            f"{path} declares no milestone. Put each unit below a heading `## Milestone <version>.<n>: <name>` "
            f"with the lines {', '.join(f'`{field}: ...`' for field in MILESTONE_FIELDS)}."
        )


def unchecked(text: str) -> set[str]:
    return {
        box[2] for box in map(BOX.match, text.splitlines()) if box and box[1] == " "
    }


def checked(text: str) -> set[str]:
    return {
        box[2] for box in map(BOX.match, text.splitlines()) if box and box[1] != " "
    }


def changed_matching(change: tuple[str, ...], patterns: list[str]) -> set[str]:
    if not patterns:
        return set()
    return set(
        git(
            "diff",
            *change,
            "--name-only",
            "--no-renames",
            "--",
            *(
                pattern if pattern.startswith(":(") else f":(glob){pattern}"
                for pattern in patterns
            ),
        ).splitlines()
    )


def has_task_list(state: dict) -> bool:
    route = state["step_results"].get("intake", {}).get("output", {}).get("choice")
    return route in TASK_ROUTES or bool(state["inputs"].get("task_ids"))


def task_list(run: str, state: dict, supplied: str | None) -> Path:
    route = state["step_results"].get("intake", {}).get("output", {}).get("choice")
    if not has_task_list(state):
        raise ValueError(
            f"Run {run} is on the {route} route, which has no task list and needs no binding."
        )
    record = RUNS / run / "feature"
    selected = state["inputs"].get("feature_directory")
    if selected:
        if supplied and Path(supplied) != Path(selected):
            raise ValueError(f"Run {run} owns {selected}, not {supplied}.")
        return Path(selected) / "tasks.md"
    if supplied:
        record.write_text(supplied + "\n")
    unit = Path(state["inputs"]["work_unit"])
    if not unit.is_absolute() and (unit / "tasks.md").is_file():
        return unit / "tasks.md"
    if not record.is_file():
        raise ValueError(
            f"Run {run} names no feature directory. Supply it: speckit-flow bind {run} --feature FEATURE_DIRECTORY"
        )
    path = Path(record.read_text().strip()) / "tasks.md"
    if not path.is_file():
        raise ValueError(f"Run {run} has no task list: {path} does not exist.")
    return path


def task_documents(
    revision: str, target: str | None = None, candidate: str | None = None
) -> dict:
    if revision == "worktree":
        paths = {str(path) for path in Path("specs").glob("*/tasks.md")}
    else:
        paths = {
            path
            for path in git(
                "ls-tree", "-r", "--name-only", revision, "--", "specs"
            ).splitlines()
            if re.fullmatch(r"specs/[^/]+/tasks\.md", path)
        }
    if target:
        paths.add(target)
    documents = {}
    existing_delivery = _destination_uncached() is None
    for path in sorted(paths):
        if path == target and candidate is not None:
            source = candidate
        elif revision == "worktree":
            source = Path(path).read_text()
        else:
            source = git("show", f"{revision}:{path}")
        if path != target and "<!-- itree-task-document:" not in source:
            continue
        if existing_delivery:
            source = re.sub(r"(?m)^- \[X\]", "- [x]", source)
        try:
            documents[path] = {"source": source, "units": units(source)}
        except ValueError as error:
            raise ValueError(f"{path} {error}. Check the itree v1 plan.") from error
    return documents


def task_graph(
    run: str, target: str, revision: str, candidate: str | None = None
) -> dict:
    import flow

    return flow.tasks(
        {
            "target": target,
            "documents": task_documents(revision, target, candidate),
            "output": str(RUNS / run / "dependencies.dot"),
        }
    )


def assignment_graph(revision: str) -> dict:
    import flow

    with tempfile.TemporaryDirectory() as temporary:
        return flow.tasks(
            {
                "target": None,
                "documents": task_documents(revision),
                "output": str(Path(temporary) / "dependencies.dot"),
            }
        )


@dataclass(frozen=True)
class AssignmentRun:
    directory: Path
    names: set[str]
    tasks: list[str]
    binding: dict | None
    reason: str
    occupied: bool
    step: str
    landed: set[str]


def assignment_runs() -> list[AssignmentRun]:
    states = [
        json.loads(path.read_text()) for path in sorted(RUNS.glob("*/state.json"))
    ]
    superseded = {state["inputs"].get("supersedes") for state in states}
    runs = []
    for state in states:
        if (
            state["workflow_id"] != "owner-sdd"
            or state["status"] in {"completed", "aborted"}
            or state["run_id"] in superseded
        ):
            continue
        directory = RUNS / state["run_id"]
        inputs = state["inputs"]
        names = {inputs["work_unit"].casefold()}
        if inputs.get("feature_directory"):
            names.add(inputs["feature_directory"].casefold())
        if (directory / "feature").exists():
            names.add((directory / "feature").read_text().strip().casefold())
        binding = directory / "binding.json"
        bound = json.loads(binding.read_text()) if binding.exists() else None
        if bound:
            names.add(bound["feature"].casefold())
        tasks = (
            inputs["task_ids"].split(",")
            if inputs.get("task_ids")
            else bound["tasks"]
            if bound
            else []
        )
        block = directory / "block"
        reason = (
            block.read_text().strip()
            if block.exists()
            else inputs.get("block_reason", "")
        )
        occupied = (directory / "holder").exists() or state["status"] not in {
            "paused",
            "failed",
        }
        ledger = directory / "units.jsonl"
        landed = (
            {
                task
                for line in ledger.read_text().splitlines()
                for task in json.loads(line)["tasks"]
            }
            if ledger.exists()
            else set()
        )
        runs.append(
            AssignmentRun(
                directory,
                names,
                tasks,
                bound,
                reason,
                occupied,
                state["current_step_id"],
                landed,
            )
        )
    return runs


def dirty_paths(feature: str, paths: list[str]) -> list[str]:
    return git(
        "status",
        "--porcelain=v1",
        "--untracked-files=all",
        "--",
        *(f":(glob){path}" for path in [f"{feature}/tasks.md", *paths]),
    ).splitlines()


def feature_owners(
    feature: str, issue: str, runs: list[AssignmentRun]
) -> list[AssignmentRun]:
    repo, number = issue.rsplit("#", 1)
    names = {
        feature.casefold(),
        issue.casefold(),
        f"https://github.com/{repo}/issues/{number}".casefold(),
    }
    return [row for row in runs if row.names & names]


def assignment_owner(
    feature: str, issue: str, unit: dict, ready: list[dict], runs: list[AssignmentRun]
) -> tuple[Path | None, list[str]]:
    owners = feature_owners(feature, issue, runs)
    if any(row.occupied for row in owners):
        return None, [
            "Feature has an active writer",
            *[row.directory.name for row in owners if row.occupied],
        ]
    matching = [
        row for row in owners if not row.tasks or set(row.tasks) & set(unit["tasks"])
    ]
    if len(matching) > 1:
        return None, [
            "Competing native owners",
            *[row.directory.name for row in matching],
        ]
    if matching:
        owner = matching[0]
        if owner.reason:
            return None, [owner.directory.name, owner.reason]
        if owner.tasks and not set(unit["tasks"]) <= set(owner.tasks):
            return None, [owner.directory.name, "Assigned unit changed"]
        if not owner.tasks and unit != ready[0]:
            return None, [
                owner.directory.name,
                "Unbound feature run must bind its first ready unit",
            ]
        if (
            owner.binding
            and {
                k: v
                for k, v in owner.binding.items()
                if k not in BINDING_FIELDS
            }
            != unit
        ):
            return None, [owner.directory.name, "Bound unit unavailable"]
        return owner.directory, []
    dirty = dirty_paths(feature, unit["paths"])
    if dirty:
        return None, ["Unowned changes intersect the new unit", *dirty]
    return None, []


def admit_unit(issue: str, feature: str, tasks: str) -> None:
    graph = assignment_graph(git("rev-parse", "HEAD"))
    first = graph["ready_by_issue"].get(issue.casefold())
    if first is None or first["feature"] != feature:
        raise ValueError(f"{issue} has no ready plan at {feature}")
    ready = graph["ready"][f"{feature}/tasks.md"]
    if len(ready) != 1 or ready[0]["tasks"] != tasks.split(","):
        raise ValueError(f"{feature}:{tasks} is not the first unfinished committed unit")
    owner, reason = assignment_owner(
        feature, issue, ready[0], ready, assignment_runs()
    )
    if reason or owner is not None:
        raise ValueError(
            "Cannot start this unit: " + "; ".join(reason or [f"Resume {owner.name}"])
        )


def _assign_commission(issue: str) -> tuple[dict | None, str | None]:
    if not RUNS.is_dir():
        return None, None
    states = []
    for path in sorted(RUNS.glob("*/state.json")):
        try:
            states.append(json.loads(path.read_text()))
        except (OSError, ValueError):
            continue
    superseded = {state.get("inputs", {}).get("supersedes") for state in states}
    tied: str | None = None
    matching: dict | None = None
    for state in states:
        if (
            state.get("workflow_id") != "systemic-investigation"
            or state.get("status") in {"completed", "aborted"}
            or state.get("run_id") in superseded
        ):
            continue
        candidate = state["run_id"]
        sealed = sealed_commission(RUNS / candidate)
        commission = sealed["commission"] if sealed else {}
        if tied is None and (
            normalized_identity(state.get("inputs", {}).get("work_unit", "")) == issue
            or commission.get("issue") == issue
        ):
            tied = candidate
        if matching is not None or sealed is None:
            continue
        if (
            commission.get("issue") != issue
            or commission.get("enforcement") != "pending"
        ):
            continue
        if Path(str(commission.get("checkout", ""))).resolve() != Path.cwd().resolve():
            continue
        workflow = commission.get("repair_workflow", "")
        if workflow not in IMPLEMENTATION_WORKFLOWS:
            continue
        delivery = commission.get("delivery") or {}
        remote = destination()
        if remote:
            matches = (
                delivery.get("kind") == "native-main"
                and delivery.get("remote") == remote
            )
        else:
            matches = (
                delivery.get("kind") == "existing-workflow-delivery"
                and delivery.get("workflow") == workflow
            )
        if matches:
            matching = sealed
    return matching, tied


def assign(repository: str, busy: set[str]) -> dict:
    from itree.cli import GithubApi, build_dag, get_repo_root
    from itree.readiness import ready_work_units
    import flow

    repo, root = get_repo_root(repository)
    dag = build_dag(repo)
    pending = GithubApi.from_repo_ref(repo).pending_closing_prs()
    revision = git("rev-parse", "HEAD")
    graph = assignment_graph(revision)
    runs = assignment_runs()
    skipped = {}
    tree = dag.materialize_root(root)
    expected = flow.tasks({"tree": json.loads(tree.model_dump_json()), "repository": repo.slug})
    first = next((node for node in ready_work_units(tree, dag)
                  if node.issue.repository_slug.casefold() == repo.slug.casefold()), None)
    if expected and (first is None or first.issue.html_url != expected):
        return {"command": None, "base_sha": revision, "skipped": {expected: ["First unfinished issue is blocked"]}}
    if first is not None:
        node = first
        issue = f"{repo.slug.casefold()}#{node.issue.number}"
        if node.issue.number in pending:
            return {"command": None, "base_sha": revision, "skipped": {issue: ["Closing PR pending"]}}
        feature = graph["feature_by_issue"].get(issue)
        if not feature:
            sealed, tied = _assign_commission(issue)
            if sealed is not None:
                commission = sealed["commission"]
                route = commission.get("route") or {}
                if route.get("kind") == "next":
                    command = shlex.join(["speckit-flow", "next", route["run"]])
                    assignment = commission.get("assignment") or {}
                    return {
                        "issue": issue,
                        "feature": assignment.get("feature"),
                        "tasks": list(assignment.get("tasks") or []),
                        "base_sha": revision,
                        "skipped": skipped,
                        "run_id": route["run"],
                        "command": command,
                    }
                command_parts = [
                    "speckit-flow",
                    "start",
                    "--workflow",
                    route.get(
                        "workflow", commission.get("repair_workflow", "owner-sdd")
                    ),
                ]
                if route.get("feature"):
                    command_parts += ["--feature", route["feature"]]
                if route.get("tasks"):
                    command_parts += ["--tasks", ",".join(route["tasks"])]
                command_parts.append(route.get("work_unit", issue))
                return {
                    "issue": issue,
                    "feature": route.get("feature"),
                    "tasks": list(route.get("tasks") or []),
                    "base_sha": revision,
                    "skipped": skipped,
                    "run_id": None,
                    "command": shlex.join(command_parts),
                }
            command = (
                shlex.join(["speckit-flow", "next", tied])
                if tied
                else shlex.join(
                    [
                        "speckit-flow",
                        "start",
                        "--workflow",
                        "systemic-investigation",
                        issue,
                    ]
                )
            )
            return {
                "issue": issue,
                "base_sha": revision,
                "skipped": skipped,
                "run_id": tied,
                "command": command,
            }
        if feature in busy:
            skipped[issue] = [f"{feature} unavailable"]
            return {"command": None, "base_sha": revision, "skipped": skipped}
        ready = graph["ready"][f"{feature}/tasks.md"]
        owners = feature_owners(feature, issue, runs)
        pending_tasks = unchecked(git("show", f"{revision}:{feature}/tasks.md"))
        for owner in owners:
            if owner.occupied or owner.reason or owner.binding or not owner.landed:
                continue
            finishing = (
                owner.tasks
                and set(owner.tasks) <= owner.landed
                and not set(owner.tasks) & pending_tasks
            )
            finalizing = (
                not ready
                and not graph["waiting"].get(issue)
                and "execute" not in owner.step.split(":")
            )
            if finishing or finalizing:
                if any(row.occupied for row in owners):
                    break
                return {
                    "issue": issue,
                    "feature": feature,
                    "tasks": owner.tasks or sorted(owner.landed),
                    "base_sha": revision,
                    "skipped": skipped,
                    "run_id": owner.directory.name,
                    "command": shlex.join(
                        ["speckit-flow", "next", owner.directory.name]
                    ),
                }
        if not ready:
            skipped[issue] = graph["waiting"].get(issue) or ["No unfinished unit"]
            return {"command": None, "base_sha": revision, "skipped": skipped}
        for unit in ready[:1]:
            tasks = ",".join(unit["tasks"])
            if f"{feature}:{tasks}" in busy:
                skipped.setdefault(issue, []).append(f"{feature}:{tasks} unavailable")
                continue
            owner, reason = assignment_owner(feature, issue, unit, ready, runs)
            if reason:
                skipped.setdefault(issue, []).extend(
                    [f"Unit {unit['unit']} ({tasks})", *reason]
                )
                continue
            command = (
                shlex.join(["speckit-flow", "next", owner.name])
                if owner
                else shlex.join(
                    [
                        "speckit-flow",
                        "start",
                        "--feature",
                        feature,
                        "--tasks",
                        tasks,
                        issue,
                    ]
                )
            )
            return {
                "issue": issue,
                "base_sha": revision,
                "skipped": skipped,
                "feature": feature,
                **unit,
                "run_id": owner.name if owner else None,
                "command": command,
            }
    return {"command": None, "base_sha": revision, "skipped": skipped}


def validate_plan(run: str, revision: str) -> dict:
    state = json.loads((RUNS / run / "state.json").read_text())
    workflow = PlanWorkflow(state["workflow_id"])
    match workflow:
        case PlanWorkflow.OWNER:
            path = task_list(run, state, None)
        case PlanWorkflow.DECOMPOSE:
            path = Path(state["inputs"]["feature_directory"]) / "tasks.md"
        case _:
            assert_never(workflow)
    graph = task_graph(run, str(path), revision)
    check_milestones(str(path), revision)
    return graph


def decomposition_write(run: str) -> dict:
    state = json.loads((RUNS / run / "state.json").read_text())
    if state["workflow_id"] != "decompose":
        raise ValueError(f"Run {run} is not a decomposition.")
    target = f"{state['inputs']['feature_directory']}/tasks.md"
    replaced = [task for task in state["inputs"].get("task_ids", "").split(",") if task]
    resume = f"Write the reviewed subtasks into {target}, stage only the affected task lists, then: speckit-flow resume {run}"
    staged = git("diff", "--cached", "--name-only", "--no-renames").splitlines()
    if not staged:
        raise ValueError(
            f"The approved split of {', '.join(replaced)} is not staged; the index is empty. {resume}"
        )
    other = [path for path in staged if Path(path).name != "tasks.md"]
    if other:
        raise ValueError(
            f"Only task lists belong to the split; also staged: {', '.join(other)}. {resume}"
        )
    if target not in staged:
        raise ValueError(f"The split does not change {target}. {resume}")
    reviewed = RUNS / run / "decomposition.md"
    if not reviewed.is_file():
        raise ValueError(f"The reviewed {reviewed} is missing.")
    candidate = git("write-tree")
    documents = task_documents(candidate, target)
    if not replaced and git("ls-tree", "HEAD", target):
        raise ValueError(f"{target} exists at HEAD; a decomposition of a whole work unit creates a new task list. {resume}")
    base = {target: git("show", f"HEAD:{target}") if replaced else ""}
    request = {
        "replacement": {
            "target": target,
            "documents": documents,
            "base": base,
            "replaced": replaced,
            "reviewed": sorted(
                set(re.findall(r"\bT\d+[a-z]?\b", reviewed.read_text()))
            ),
        }
    }
    import flow

    try:
        split = flow.tasks(request)
    except ValueError as error:
        raise ValueError(f"{error} {resume}") from error
    task_graph(run, target, candidate)
    check_milestones(target, candidate)
    return {**split, "paths": staged}


def return_point(text: str) -> int:
    offset = 0
    heading = None
    for line in text.splitlines(keepends=True):
        if UNIT.fullmatch(line.rstrip("\r\n")):
            heading = offset
        elif heading is not None and (box := BOX.match(line)) and box[1] == " ":
            return heading
        offset += len(line)
    return text.find(END)


def returned_unit(head: str, candidate: str) -> dict:
    if candidate == head:
        return {}
    point = return_point(head)
    known = {unit["unit"] for unit in units(head)}
    extra = [unit for unit in units(candidate) if unit["unit"] not in known]
    if point >= 0 and len(extra) == 1:
        prefix = head[:point]
        suffix = ORDER.sub(
            lambda match: f"{match[1]}{int(match[2]) + len(extra[0]['tasks'])}",
            head[point:],
        )
        addition = candidate[point : len(candidate) - len(suffix)]
        if (
            candidate == prefix + addition + suffix
            and len(units(addition)) == 1
            and set(extra[0]["tasks"]) == unchecked(addition)
        ):
            milestones(candidate)
            return {"returned": hashlib.sha256(addition.encode()).hexdigest()}
    raise ValueError(
        "Only a new unchecked unit may be inserted, immediately before the first "
        "unfinished unit or, when every unit is finished, before the itree end "
        "marker, with the order of each later task increased by its task count."
    )


def replaced_by_decomposition(
    state: dict, binding: dict, feature: str, planned: list[dict]
) -> bool:
    consumed = state["inputs"].get("decompositions", "")
    if (
        not consumed
        or state["status"] != "paused"
        or "execute" not in state["current_step_id"].split(":")
    ):
        return False
    if binding["feature"] != feature or any(
        set(binding["tasks"]) & set(unit["tasks"]) for unit in planned
    ):
        return False
    child_id = consumed.rsplit(",", 1)[-1]
    child = json.loads((RUNS / child_id / "state.json").read_text())
    return (
        child["workflow_id"] == "decompose"
        and child["status"] == "completed"
        and child["inputs"]["parent_run"] == state["run_id"]
        and child["inputs"]["feature_directory"] == feature
        and child["inputs"].get("task_ids", "").split(",") == binding["tasks"]
        and child["step_results"]["plan-decomposition"]["output"]["choice"]
        == "decomposed"
    )


def bind(run: str, supplied: str | None, supplied_tasks: str | None = None) -> None:
    require_native_main_preflight(run, f"speckit-flow bind {run}")
    state = json.loads((RUNS / run / "state.json").read_text())
    if os.environ.get("SPECKIT_IMPLEMENTATION_ONLY") == "1" and not (
        state["workflow_id"] == "owner-sdd"
        and state["status"] == "paused"
        and "execute" in (state["current_step_id"] or "").split(":")
        and supplied is None
        and supplied_tasks is None
    ):
        raise ValueError(
            "This implementation worker may bind only at its implementation gate."
        )
    binding = RUNS / run / "binding.json"
    previous = json.loads(binding.read_text()) if binding.exists() else None
    workflow_now, identity_now, feature_now, tasks_now = run_context(run, state)
    early_tasks = tuple(
        value for value in (state["inputs"].get("task_ids") or "").split(",") if value
    )
    if workflow_now in IMPLEMENTATION_WORKFLOWS:
        require_commission(
            workflow=workflow_now,
            identity=identity_now,
            feature=feature_now,
            tasks=early_tasks,
            run_id=run,
            attempted=f"speckit-flow bind {run}",
        )
    assigned = state["inputs"].get("task_ids", "")
    recover_scope = bool(
        supplied_tasks
        and not assigned
        and previous is None
        and state["status"] == "paused"
        and state["current_step_id"] == "intake"
        and state["inputs"].get("block_reason")
        and supplied
    )
    if (
        supplied_tasks
        and not recover_scope
        and supplied_tasks != assigned
    ):
        raise ValueError("Use the exact task scope of the native assignment.")
    if recover_scope:
        path = Path(supplied) / "tasks.md"
    else:
        path = task_list(run, state, None if previous is not None else supplied)
    text = path.read_text().strip()
    planned = units(text)
    if (
        previous is not None
        and (
            (supplied and Path(supplied) != path.parent)
            or not replaced_by_decomposition(state, previous, str(path.parent), planned)
        )
    ):
        raise ValueError(
            f"A binding is open in {binding}. Commit its unit before the next binding."
        )
    base = git("rev-parse", "HEAD")
    committed = git("show", f"{base}:{path}")
    returned = returned_unit(committed, text)
    existing = units(committed)
    inserted = next((unit for unit in planned if unit not in existing), None)
    graph = task_graph(run, str(path), base, text)
    if not graph["ready"]:
        raise ValueError(
            "\n".join(graph["waiting"]) or f"{path} has no unfinished unit."
        )
    scope = supplied_tasks if recover_scope else assigned
    exact = re.fullmatch(r"specs/[^/:]+:(T[0-9]+[a-z]?(?:,T[0-9]+[a-z]?)*)", identity_now)
    if exact and not scope:
        scope = exact[1]
    ready = graph["ready"][:1]
    returned_to_scope = False
    if scope:
        selected = set(scope.split(","))
        if returned and not (selected & unchecked(git("show", f"{base}:{path}"))):
            returned_to_scope = True
            ready = [unit for unit in ready if unit == inserted]
        else:
            ready = [unit for unit in ready if set(unit["tasks"]) <= selected]
        if not ready:
            raise ValueError(f"{path}: the assigned tasks {scope} are not ready.")
    unit = ready[0]
    if workflow_now in IMPLEMENTATION_WORKFLOWS:
        require_commission(
            workflow=workflow_now,
            identity=identity_now,
            feature=str(path.parent),
            tasks=early_tasks if returned_to_scope else tuple(unit["tasks"]),
            run_id=run,
            attempted=f"speckit-flow bind {run}",
        )
    if recover_scope:
        issue = state["inputs"]["work_unit"].casefold()
        owner = graph["ready_by_issue"].get(issue)
        if (
            owner is None
            or owner["feature"] != str(path.parent)
            or unit["tasks"] != supplied_tasks.split(",")
        ):
            raise ValueError(
                "The blocked intake must bind the exact previously assigned unit of its owning issue."
            )
        (RUNS / run / "feature").write_text(str(path.parent) + "\n")
    if returned and unit != inserted:
        raise ValueError(
            f"Complete the ready unit {unit['unit']} before adding another unit."
        )
    milestone = unit_milestone(text, unit["unit"])
    budget = (
        {
            "budget": {
                "milestone": milestone["milestone"],
                "hours": milestone["budgets"][unit["unit"]],
                "bound_at": time.time(),
            }
        }
        if milestone
        else {}
    )
    record = {**unit, **returned, **budget, "base_sha": base, "feature": str(path.parent)}
    binding.write_text(json.dumps(record) + "\n")
    print(json.dumps(record))


PREPARE_STEPS = {
    "prepare-focused",
    "prepare-focused-reproduce",
    "prepare-focused-intake",
    "prepare-focused-isolate",
}
PLANNED_ROUTES = {"feature", "revise", "plan", "checklist", "tasks", "analyze"}


def prepare_focused() -> int:
    run = os.environ.get("SPECKIT_PREPARE_RUN", "")
    if not re.fullmatch(r"[a-f0-9-]+", run):
        raise ValueError("Request focused preparation from the native gate.")
    directory = RUNS / run
    state = json.loads((directory / "state.json").read_text())
    if (
        state["run_id"] != run
        or state["workflow_id"] not in {"owner-sdd", "systemic-investigation"}
        or state["status"] != "running"
        or not PREPARE_STEPS & set(state["current_step_id"].split(":"))
    ):
        raise ValueError(
            "Focused preparation belongs to a running native focused-preparation step."
        )
    workflow_now, identity_now, feature_now, tasks_now = run_context(run, state)
    route = (
        state.get("step_results", {}).get("intake", {}).get("output", {}).get("choice")
    )
    scope: dict[str, str | list[str]] = {}
    if workflow_now == "owner-sdd" and route in PLANNED_ROUTES:
        binding_path = directory / "binding.json"
        if not binding_path.is_file():
            raise ValueError(
                "Bind the planned unit before requesting focused preparation."
            )
        binding = json.loads(binding_path.read_text())
        require_commission(
            workflow=workflow_now,
            identity=identity_now,
            feature=binding["feature"],
            tasks=tuple(binding["tasks"]),
            run_id=run,
            attempted=f"focused preparation for {run}",
        )
        tasks = f"{binding['feature']}/tasks.md"
        planned = units(git("show", f"{binding['base_sha']}:{tasks}"))
        unit = next(
            (
                u
                for u in planned
                if u["unit"] == binding["unit"] and u["tasks"] == binding["tasks"]
            ),
            None,
        )
        if unit is None or not unit.get("preparation"):
            raise ValueError(
                "The bound unit has no committed focused preparation declaration."
            )
        command = shlex.split(unit["preparation"])
        if (
            len(command) < 2
            or command[0] != "just"
            or command[1].startswith("-")
            or "=" in command[1]
        ):
            raise ValueError(
                "Focused preparation must name a planned just recipe and its arguments."
            )
        scope = {"unit": binding["unit"], "tasks": binding["tasks"]}
    else:
        if workflow_now in IMPLEMENTATION_WORKFLOWS:
            require_commission(
                workflow=workflow_now,
                identity=identity_now,
                feature=feature_now,
                tasks=tasks_now,
                run_id=run,
                attempted=f"focused preparation for {run}",
            )
        if not re.search(
            r"^_prepare-test\s*:", git("show", "HEAD:justfile"), re.MULTILINE
        ):
            raise ValueError(
                "The committed justfile defines no private _prepare-test recipe for focused preparation."
            )
        command = ["just", "_prepare-test"]
    start = time.monotonic()
    result = subprocess.run(
        ["timeout", "--kill-after=5s", "300s", *command],
        capture_output=True,
        text=True,
        errors="replace",
    )
    evidence = {
        **scope,
        "command": command,
        "elapsed_seconds": time.monotonic() - start,
        "exit_code": result.returncode,
        "stdout": result.stdout,
        "stderr": result.stderr,
    }
    with (directory / "focused-preparation.jsonl").open("a") as log:
        log.write(json.dumps(evidence) + "\n")
    print(json.dumps(evidence))
    return result.returncode


def tick(text: str, tasks: set[str], mark: str) -> str:
    lines = text.split("\n")
    for index, line in enumerate(lines):
        box = BOX.match(line)
        if box and box[2] in tasks:
            lines[index] = f"- [{mark}]" + line[5:]
    return "\n".join(lines)


def stage_unit(run: str, message: str, paths: list[str]) -> None:
    """Prepare the existing native checkpoint from the author's explicit paths."""
    if not re.fullmatch(r"[a-f0-9-]+", run):
        raise ValueError("Use an actual native workflow run ID.")
    directory = RUNS / run
    state = json.loads((directory / "state.json").read_text())
    workflow_now, identity_now, feature_now, tasks_now = run_context(run, state)
    if workflow_now in IMPLEMENTATION_WORKFLOWS:
        require_commission(
            workflow=workflow_now,
            identity=identity_now,
            feature=feature_now,
            tasks=tasks_now,
            run_id=run,
            attempted=f"checkpoint preparation for {run}",
        )
    step = state["current_step_id"].split(":")
    if state["workflow_id"] != "owner-sdd" or not (
        (state["status"] == "paused" and "execute" in step)
        or (state["status"] == "failed" and "git-commit-execute" in step)
    ):
        raise ValueError(
            "Checkpoint inputs belong to a bound implementation or failed commit step."
        )
    binding = json.loads((directory / "binding.json").read_text())
    tasks = Path(binding["feature"]) / "tasks.md"
    paths = list(dict.fromkeys(paths))
    if not message.strip() or not paths:
        raise ValueError("Supply changed file paths and a commit message.")
    root = Path.cwd().resolve()
    configured = os.environ.get("SPECKIT_EDITABLE_ROOTS")
    roots = [root / path for path in json.loads(configured)] if configured else None
    for name in paths:
        path = Path(name)
        if (
            path.is_absolute()
            or ".." in path.parts
            or ".git" in path.parts
            or "\n" in name
            or path == tasks
            or path.is_dir()
        ):
            raise ValueError(
                f"Specify an individual repository-relative changed file: {name}"
            )
        if roots is not None and (
            (root / path).resolve() != root / path
            or not any((root / path).is_relative_to(allowed) for allowed in roots)
        ):
            raise ValueError(
                f"Path is outside the worker's editable directories: {name}"
            )
    text = tasks.read_text()
    checked = set(binding["tasks"])
    original = tick(text, checked, " ")
    returned = returned_unit(git("show", f"HEAD:{tasks}"), original.strip())
    if returned.get("returned") != binding.get("returned"):
        raise ValueError(f"{tasks} has changed outside the bound unit.")
    subprocess.run(["git", "--literal-pathspecs", "add", "--", *paths], check=True)
    tasks.write_text(tick(original, checked, "x"))
    subprocess.run(
        ["git", "--literal-pathspecs", "add", "-f", "--", str(tasks)], check=True
    )
    (directory / "commit-paths.txt").write_text("\n".join(paths) + "\n")
    (directory / "commit-message.txt").write_text(message + "\n")


def unit_paths(run: str, binding: dict) -> tuple[list[str], list[str]]:
    listing = RUNS / run / "commit-paths.txt"
    if not listing.is_file():
        raise ValueError(
            f"Write the files of unit {binding['unit']}, one per line, in {listing}, then: speckit-flow resume {run}"
        )
    listed = sorted(
        {line.strip() for line in listing.read_text().splitlines() if line.strip()}
    )
    tasks_path = f"{binding['feature']}/tasks.md"
    owners = check_unit(
        run,
        binding,
        listed,
        "HEAD",
        ("--cached",),
        git("show", f":{tasks_path}"),
        f"The staged {tasks_path}",
        f"Remove it from {listing.name} and unstage it.",
    )
    return list(dict.fromkeys([*listed, tasks_path])), [
        path for path in listed if not owners[path]
    ]


def check_unit(
    run: str,
    binding: dict,
    listed: list[str],
    before: str,
    change: tuple[str, ...],
    after_tasks: str,
    subject: str,
    correction: str,
) -> dict[str, list[dict]]:
    tasks_path = f"{binding['feature']}/tasks.md"
    bound = set(binding["tasks"])
    head = git("show", f"{before}:{tasks_path}")
    expected = tick(after_tasks, bound, " ")
    returned = returned_unit(head, expected)
    if returned.get("returned") != binding.get("returned") or after_tasks != tick(
        expected, bound, "x"
    ):
        raise ValueError(
            f"{subject} changes more than the boxes of {', '.join(binding['tasks'])}."
        )
    left = sorted(bound & unchecked(after_tasks))
    if left:
        raise ValueError(f"{subject} does not check {', '.join(left)}.")
    graph = task_graph(run, tasks_path, before, expected)
    selected = {
        key: value
        for key, value in binding.items()
        if key not in BINDING_FIELDS
    }
    if selected not in graph["ready"]:
        raise ValueError(
            f"{tasks_path} {binding['tasks']} is no longer ready. "
            + " ".join(graph["waiting"])
        )
    if any(
        re.fullmatch(r"specs/[^/]+/tasks\.md", path) and path != tasks_path
        for path in listed
    ):
        raise ValueError(f"The unit can change only its own task list {tasks_path}.")
    changed = set(git("diff", *change, "--name-only", "--no-renames").splitlines())
    for path in listed:
        if path not in changed:
            raise ValueError(
                f"{path} is listed in commit-paths.txt and has no staged change."
            )
    own = changed_matching(change, binding["paths"])
    open_tasks = unchecked(head)
    owners: dict[str, list[dict]] = {path: [] for path in listed}
    for unit in units(after_tasks):
        for path in changed_matching(change, unit["paths"]) & set(listed):
            owners[path].append(unit)
    for path in listed:
        if (
            path not in own
            and owners[path]
            and all(open_tasks & set(unit["tasks"]) for unit in owners[path])
        ):
            raise ValueError(
                f"{path} belongs to unit {', '.join(unit['unit'] for unit in owners[path])}, which has not landed. {correction}"
            )
    return owners


def commit_index(message: str, env: dict[str, str] | None = None) -> dict[str, str]:
    parent = git("rev-parse", "HEAD")
    before = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
    message_path = Path(
        git("rev-parse", "--path-format=absolute", "--git-path", "speckit-unit-message")
    )
    message_path.write_text(message, encoding="utf-8")
    commit_env = {
        **(env if env is not None else os.environ),
        "SPECKIT_COMMIT_MESSAGE_FILE": str(message_path),
    }
    try:
        subprocess.run(
            ["git", "commit", "-F", str(message_path)],
            text=True,
            env=commit_env,
            stdout=sys.stderr,
            check=True,
        )
    finally:
        message_path.unlink(missing_ok=True)
    tree = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
    revision = git("rev-parse", "HEAD")
    if (
        git("show", "-s", "--format=%T", revision) != tree
        or git("show", "-s", "--format=%P", revision) != parent
    ):
        raise ValueError("The committed tree or parent changed during the operation.")
    if tree != before:
        diff = ("diff", "--name-only", "--no-renames", "-z")
        submitted = set(git(*diff, "--diff-filter=AM", parent, before).split("\0"))
        rewritten = set(git(*diff, before, tree).split("\0"))
        if rewritten - submitted or git(*diff, "--diff-filter=m", before, tree):
            raise ValueError("A commit hook changed more than the submitted files.")
        if env is not None:
            git("read-tree", "-i", "-m", before, tree)
    return {"commit": revision, "tree": tree, "parent": parent}


def commit_paths(
    message: str, paths: list[str], validate_run: str | None = None
) -> dict:
    index = Path(git("rev-parse", "--git-path", "speckit-unit-index")).resolve()
    env = {**os.environ, "GIT_INDEX_FILE": str(index)}
    raw = git(
        "diff", "--cached", "--raw", "--no-abbrev", "--no-renames", "-z", "--", *paths
    ).split("\0")
    entries = "".join(
        f"{meta.split()[1]} {meta.split()[3]}\t{path}\n"
        for meta, path in zip(raw[0::2], raw[1::2])
    )
    try:
        subprocess.run(["git", "read-tree", "HEAD"], env=env, check=True)
        subprocess.run(
            ["git", "update-index", "--index-info"],
            input=entries,
            text=True,
            env=env,
            check=True,
        )
        if validate_run:
            candidate = subprocess.check_output(
                ["git", "write-tree"], env=env, text=True
            ).strip()
            validate_plan(validate_run, candidate)
        result = commit_index(message, env)
    finally:
        index.unlink(missing_ok=True)
    return result


def publish_timing() -> list[str]:
    subprocess.run(["ai-review-ci", "timing-publish", "."], stdout=sys.stderr, check=True)
    published = set(
        git("ls-tree", "-r", "-z", "--name-only", "HEAD", "--", TIMING).split("\0")
    )
    records = sorted(
        path.as_posix()
        for path in Path(TIMING).rglob("*.jsonl")
        if path.is_file()
        and not path.name.startswith(".")
        and path.as_posix() not in published
    )
    if records:
        git("add", "-f", "--", *records)
    return records


def bound_unit(run: str) -> dict:
    binding_path = RUNS / run / "binding.json"
    if not binding_path.is_file():
        raise ValueError(
            f"No unit is bound. Run speckit-flow bind {run}, then speckit-flow resume {run}."
        )
    binding = json.loads(binding_path.read_text())
    state = json.loads((RUNS / run / "state.json").read_text())
    workflow_now, identity_now, feature_now, tasks_now = run_context(run, state)
    if workflow_now in IMPLEMENTATION_WORKFLOWS:
        require_commission(
            workflow=workflow_now,
            identity=identity_now,
            feature=feature_now,
            tasks=tasks_now,
            run_id=run,
            attempted=f"native Git checkpoint for {run}",
        )
    return binding


def close_unit(run: str, binding: dict, revision: str) -> None:
    with (RUNS / run / "units.jsonl").open("a") as ledger:
        ledger.write(
            json.dumps(
                {
                    "unit": binding["unit"],
                    "tasks": binding["tasks"],
                    "sha": revision,
                }
            )
            + "\n"
        )
    (RUNS / run / "binding.json").unlink()
    (RUNS / run / "commit-paths.txt").unlink(missing_ok=True)


def record_delivered_unit(run: str) -> dict:
    binding = bound_unit(run)
    tasks_path = f"{binding['feature']}/tasks.md"
    bound = set(binding["tasks"])
    retry = f"Commit unit {binding['unit']} with its checked boxes, then: speckit-flow resume {run}"
    left = sorted(bound & unchecked(git("show", f"HEAD:{tasks_path}")))
    if left:
        raise ValueError(f"{tasks_path} at HEAD does not check {', '.join(left)}. {retry}")
    commits = git(
        "rev-list", "--topo-order", "--no-merges", f"{binding['base_sha']}..HEAD", "--", tasks_path
    ).splitlines()
    revision = next(
        (
            commit
            for commit in commits
            if bound <= checked(git("show", f"{commit}:{tasks_path}"))
            and not bound <= checked(git("show", f"{commit}^:{tasks_path}"))
        ),
        None,
    )
    if revision is None:
        raise ValueError(
            f"No commit after {binding['base_sha']} checks {', '.join(binding['tasks'])} in {tasks_path}. {retry}"
        )
    parent = git("rev-parse", f"{revision}^")
    after = git("show", f"{revision}:{tasks_path}")
    listed = [
        path
        for path in git(
            "diff", parent, revision, "--name-only", "--no-renames"
        ).splitlines()
        if path != tasks_path
    ]
    owners = check_unit(
        run,
        binding,
        listed,
        parent,
        (parent, revision),
        tick(after, bound - unchecked(after), "x"),
        f"{tasks_path} in commit {revision}",
        f"Revert commit {revision}, commit the unit without that file, then: speckit-flow resume {run}",
    )
    close_unit(run, binding, revision)
    (RUNS / run / "commit-message.txt").unlink(missing_ok=True)
    return {
        "commit": revision,
        "tree": git("rev-parse", f"{revision}^{{tree}}"),
        "parent": parent,
        "unit": binding["unit"],
        "tasks": binding["tasks"],
        "undeclared": [path for path in listed if not owners[path]],
    }


def commit_unit(run: str, step: str, message: str) -> dict:
    binding = bound_unit(run)
    paths, undeclared = unit_paths(run, binding)
    body = message
    trailers = [
        f"Spec-Kit-Run: {run}",
        f"Spec-Kit-Step: {step}",
        f"Spec-Kit-Tasks: {', '.join(binding['tasks'])}",
    ]
    if undeclared:
        trailers.append(f"Spec-Kit-Undeclared: {', '.join(undeclared)}")
    result = commit_paths(
        body + "\n\n" + "\n".join(trailers) + "\n", [*paths, *publish_timing()]
    )
    close_unit(run, binding, result["commit"])
    return {**result, "unit": binding["unit"], "tasks": binding["tasks"]}


def failed_conflict(run: str, step: str) -> dict | None:
    state = json.loads((RUNS / run / "state.json").read_text())
    result = state.get("step_results", {}).get(step, {})
    output = result.get("output", {})
    if (
        result.get("status") != "failed"
        or not isinstance(output, dict)
        or "stderr" not in output
    ):
        return None
    match = re.search(
        r"The remote main ([0-9a-f]{40}) conflicts with ([0-9a-f]{40}):\n",
        output["stderr"],
    )
    if match is None:
        return None
    conflicts = sorted(
        set(re.findall(r"(?m)^\d{6} [0-9a-f]{40} [123]\t(.+)$", output["stderr"]))
    )
    if not conflicts:
        raise ValueError(f"Run {run} has no recorded conflict paths at {step}.")
    return {"source": match[2], "remote": match[1], "conflicts": conflicts}


def automatic_merge(source: str, remote: str) -> tuple[str, list[str], str]:
    merged = subprocess.run(
        ["git", "merge-tree", "--write-tree", "--name-only", source, remote],
        capture_output=True,
        text=True,
    )
    if merged.returncode == 0:
        return merged.stdout.splitlines()[0], [], merged.stdout
    if merged.returncode != 1:
        raise ValueError(merged.stdout)
    rows = merged.stdout.splitlines()
    tree = rows[0]
    conflicts = []
    for row in rows[1:]:
        if not row:
            break
        conflicts.append(row)
    if not conflicts:
        raise ValueError(
            f"The conflict at {source} and {remote} has no conflicted path records."
        )
    return tree, sorted(set(conflicts)), merged.stdout


def resolved_tree(head: str, automatic_tree: str, conflicts: list[str]) -> str:
    if git("ls-files", "--unmerged"):
        raise ValueError(
            f"The conflict resolution has unresolved index entries: {git('ls-files', '--unmerged')}"
        )
    staged = set(
        git("diff", "--cached", "--name-only", "--no-renames", "-z", head, "--").split(
            "\0"
        )
    ) - {""}
    if staged != set(conflicts):
        raise ValueError(
            f"Staged paths {sorted(staged)} do not resolve exactly {conflicts}."
        )
    unstaged = git("diff", "--name-only", "--no-renames", "-z", "--", *conflicts).split(
        "\0"
    )
    if unstaged != [""]:
        raise ValueError(
            f"Conflict paths have further unstaged edits: {sorted(set(unstaged) - {''})}"
        )
    index = Path(
        git(
            "rev-parse",
            "--path-format=absolute",
            "--git-path",
            "speckit-conflict-index",
        )
    ).resolve()
    env = {**os.environ, "GIT_INDEX_FILE": str(index)}
    entries = {}
    for row in git("ls-files", "--stage", "-z", "--", *conflicts).split("\0"):
        if not row:
            continue
        metadata, path = row.split("\t", 1)
        mode, oid, stage = metadata.split()
        if stage != "0":
            raise ValueError(f"Unresolved index entry: {row}")
        entries[path] = (mode, oid)
    updates = []
    for path in conflicts:
        if path in entries:
            mode, oid = entries[path]
            updates.append(f"{mode} {oid}\t{path}")
        else:
            updates.append(f"0 {'0' * 40}\t{path}")
    try:
        subprocess.run(["git", "read-tree", automatic_tree], env=env, check=True)
        subprocess.run(
            ["git", "update-index", "--index-info"],
            input="\n".join(updates) + "\n",
            text=True,
            env=env,
            check=True,
        )
        return subprocess.check_output(
            ["git", "write-tree"], env=env, text=True
        ).strip()
    finally:
        index.unlink(missing_ok=True)


def advance_to_merge(head: str, merged_target: str) -> None:
    subprocess.run(
        ["git", "read-tree", "-m", "-u", head, merged_target],
        stdout=sys.stderr,
        check=True,
    )
    git(
        "update-ref",
        "-m",
        "speckit: merge remote main",
        "refs/heads/main",
        merged_target,
        head,
    )


def merge_incoming(url: str, run: str, step: str) -> str | None:
    git("fetch", url, "refs/heads/main")
    head = git("rev-parse", "HEAD")
    target = git("rev-parse", "FETCH_HEAD")
    checkpoint = RUNS / run / "merge-conflict.json"
    previous = json.loads(checkpoint.read_text()) if checkpoint.exists() else None
    refreshed = False
    if previous is not None and (
        previous.get("run") != run
        or previous.get("step") != step
        or previous.get("source") != head
    ):
        raise ValueError(
            "The local or remote revision differs from the recorded conflict occurrence."
        )
    if previous is not None and previous.get("remote") != target:
        if subprocess.run(
            ["git", "merge-base", "--is-ancestor", previous["remote"], target]
        ).returncode:
            raise ValueError(
                "The local or remote revision differs from the recorded conflict occurrence."
            )
        automatic_tree, conflicts, _output = automatic_merge(head, previous["remote"])
        if (
            previous.get("tree", automatic_tree) != automatic_tree
            or previous["conflicts"] != conflicts
        ):
            raise ValueError(
                "The conflicted tree or path set differs from the original failed occurrence."
            )
        merged_target = git(
            "commit-tree",
            resolved_tree(head, automatic_tree, conflicts),
            "-p",
            head,
            "-p",
            previous["remote"],
            "-m",
            "Merge remote main",
        )
        advance_to_merge(head, merged_target)
        head = merged_target
        previous = None
        refreshed = True
    if (
        previous is None
        and subprocess.run(
            ["git", "merge-base", "--is-ancestor", target, head]
        ).returncode
        == 0
    ):
        if refreshed:
            checkpoint.unlink(missing_ok=True)
        return
    legacy = previous or (None if refreshed else failed_conflict(run, step))
    published_source = (
        previous is None
        and legacy is not None
        and subprocess.run(
            ["git", "merge-base", "--is-ancestor", legacy["source"], target]
        ).returncode
        == 0
    )
    if (
        previous is None
        and subprocess.run(
            ["git", "merge-base", "--is-ancestor", head, target]
        ).returncode
        == 0
        and (legacy is None or published_source)
    ):
        merged_target = target
        accepted = False
        automatic_tree = None
    else:
        if published_source:
            return legacy["source"]
        if legacy is not None and (
            legacy["source"] != head or legacy["remote"] != target
        ):
            raise ValueError(
                "The local or remote revision differs from the original failed conflict occurrence."
            )
        automatic_tree, conflicts, _output = automatic_merge(head, target)
        if legacy is not None and not conflicts:
            raise ValueError("The recorded conflict no longer exists.")
        if not conflicts:
            merged_target = git(
                "commit-tree",
                automatic_tree,
                "-p",
                head,
                "-p",
                target,
                "-m",
                "Merge remote main",
            )
            accepted = False
        else:
            if legacy is not None and (
                legacy.get("tree", automatic_tree) != automatic_tree
                or legacy["conflicts"] != conflicts
            ):
                raise ValueError(
                    "The conflicted tree or path set differs from the original failed occurrence."
                )
            record = {
                "run": run,
                "step": step,
                "source": head,
                "remote": target,
                "tree": automatic_tree,
                "conflicts": conflicts,
            }
            checkpoint.write_text(json.dumps(record, sort_keys=True) + "\n")
            merged_target = git(
                "commit-tree",
                resolved_tree(head, automatic_tree, conflicts),
                "-p",
                head,
                "-p",
                target,
                "-m",
                "Merge remote main",
            )
            accepted = True
    advance_to_merge(head, merged_target)
    if accepted or refreshed:
        checkpoint.unlink(missing_ok=True)


def recorded_unit(run: str, step: str, state: dict) -> str | None:
    rows = landed_units(run)
    if rows and step == "git-push-execute":
        return rows[-1]["sha"]
    output = (
        state.get("step_results", {})
        .get(step.replace("git-push-", "git-commit-"), {})
        .get("output", {})
    )
    lines = [line for line in (output.get("stdout") or "").splitlines() if line.strip()]
    commit = json.loads(lines[-1]).get("commit") if lines else None
    rows = {
        row["replaced"]: row
        for row in map(json.loads, replacement_rows(run))
    }
    while commit in rows:
        commit = rows[commit]["commit"]
    return commit


def replacement_rows(run: str) -> list[str]:
    record = RUNS / run / "replaced-units.jsonl"
    if not record.is_file():
        return []
    return [line for line in record.read_text().splitlines() if line.strip()]


def landed_units(run: str) -> list[dict]:
    ledger = RUNS / run / "units.jsonl"
    if not ledger.is_file():
        return []
    return [json.loads(line) for line in ledger.read_text().splitlines() if line.strip()]


def pushed_together(run: str, state: dict, unit: str) -> tuple[list[str], list[str]]:
    rows = landed_units(run)
    names = {row["unit"] for row in rows if row["sha"] == unit}
    _, _, feature, _ = run_context(run, state)
    if not names or feature is None:
        return [unit], []
    text = git("show", f"{unit}:{feature}/tasks.md")
    milestone = unit_milestone(text, next(iter(names)))
    if milestone:
        names |= {row["unit"] for row in rows} & set(milestone["budgets"])
    return (
        [row["sha"] for row in rows if row["unit"] in names],
        [path for entry in units(text) if entry["unit"] in names for path in entry["paths"]],
    )


def held_milestone(run: str, step: str) -> dict | None:
    state = json.loads((RUNS / run / "state.json").read_text())
    choice = state.get("step_results", {}).get("execute", {}).get("output", {}).get("choice")
    rows = landed_units(run)
    _, _, feature, _ = run_context(run, state)
    if "git-push-execute" not in step.split(":") or choice != "task_done" or not rows or feature is None:
        return None
    text = git("show", f"HEAD:{feature}/tasks.md")
    milestone = unit_milestone(text, rows[-1]["unit"])
    if milestone is None:
        return None
    left = [
        entry["unit"]
        for entry in units(text)
        if entry["unit"] in milestone["budgets"] and set(entry["tasks"]) & unchecked(text)
    ]
    return {"milestone": milestone["milestone"], "waits_for_units": left} if left else None


def replace_unit(run: str, step: str) -> None:
    state = json.loads((RUNS / run / "state.json").read_text())
    attempt = RUNS / run / "push-attempt.json"
    refused = state.get("step_results", {}).get(step, {}).get("status") == "failed" or (
        attempt.is_file() and json.loads(attempt.read_text())["step"] == step
    )
    if not refused or (RUNS / run / "merge-conflict.json").exists():
        return
    unit = recorded_unit(run, step, state)
    staged = set(
        git("diff", "--cached", "--name-only", "--no-renames", "-z").split("\0")
    ) - {""}
    if unit is None or not staged:
        return
    commits, patterns = pushed_together(run, state, unit)
    changed = {
        path
        for commit in commits
        for path in git(
            "diff-tree", "--no-commit-id", "--name-only", "-r", "--no-renames", "-z",
            f"{commit}^", commit,
        ).split("\0")
    } - {""}
    scoped = sorted(staged & (changed | changed_matching(("--cached",), patterns)))
    outside = sorted(staged - set(scoped))
    if outside:
        print(
            f"Staged paths outside the unit commit {unit} stay staged and are not part of its correction: {', '.join(outside)}",
            file=sys.stderr,
        )
    if not scoped:
        return
    head = git("rev-parse", "HEAD")
    parents = git("show", "-s", "--format=%P", head).split()
    own_merge = (
        len(parents) == 2
        and parents[0] == unit
        and git("show", "-s", "--format=%s", head) == "Merge remote main"
    )
    if head != unit and not own_merge:
        raise ValueError(
            f"The commit {head} above the unit commit {unit} of run {run} contains the failing unit, "
            f"so neither this run nor the owner of {head} can publish until that owner removes {head} from above the unit."
        )
    delta = subprocess.run(
        ["git", "diff", "--cached", "--binary", "--full-index", "--no-renames", head, "--", *scoped],
        capture_output=True,
        check=True,
    ).stdout
    index = Path(git("rev-parse", "--git-path", "speckit-unit-index")).resolve()
    env = {**os.environ, "GIT_INDEX_FILE": str(index)}
    parent = git("rev-parse", f"{unit}^")
    try:
        subprocess.run(["git", "read-tree", unit], env=env, check=True)
        applied = subprocess.run(
            ["git", "apply", "--cached"], input=delta, env=env, capture_output=True
        )
        if applied.returncode:
            raise ValueError(
                f"The staged correction of {', '.join(scoped)} does not apply to the unit commit {unit}: {applied.stderr.decode()}"
            )
        git("update-ref", "-m", "speckit: replace the unit commit", "refs/heads/main", parent, head)
        try:
            result = commit_index(git("show", "-s", "--format=%B", unit) + "\n", env)
        except (ValueError, subprocess.CalledProcessError):
            git("update-ref", "-m", "speckit: keep the unit commit", "refs/heads/main", head)
            raise
    finally:
        index.unlink(missing_ok=True)
    with (RUNS / run / "replaced-units.jsonl").open("a") as record:
        record.write(json.dumps({"replaced": unit, **result}) + "\n")
    ledger = RUNS / run / "units.jsonl"
    if ledger.is_file():
        rows = [json.loads(line) for line in ledger.read_text().splitlines() if line.strip()]
        ledger.write_text(
            "".join(
                json.dumps({**row, "sha": result["commit"]} if row["sha"] == unit else row) + "\n"
                for row in rows
            )
        )


def own_work(paths: list[str]) -> bool:
    return (
        os.environ.get("SPECKIT_TRIVIAL") == "1"
        or bool(paths)
        and all(path.startswith(DEFINITIONS) for path in paths)
    )


def guard_commit() -> None:
    if destination() is None and not os.environ.get("SPECKIT_GIT_RUN"):
        return
    if not os.environ.get("SPECKIT_GIT_RUN") and own_work(
        git("diff", "--cached", "--name-only", "--no-renames").splitlines()
    ):
        return
    if os.environ.get("SPECKIT_GIT_STEP", "").startswith("git-push-"):
        run, _ = active_stage("push")
        state = json.loads((RUNS / run / "state.json").read_text())
        unit = recorded_unit(run, os.environ["SPECKIT_GIT_STEP"], state)
        if unit is None or git("rev-parse", "HEAD") != git("rev-parse", f"{unit}^"):
            raise ValueError(
                "A push step commits only the replacement of its run's unit commit."
            )
    else:
        active_stage("commit")
    if git("symbolic-ref", "--short", "HEAD") != "main":
        raise ValueError("Native workflow checkpoints belong on main.")


def guard_push(url: str, refs: Path) -> None:
    if (
        remote_slug(url) != TARGET
        and destination() is None
        and not os.environ.get("SPECKIT_GIT_RUN")
    ):
        return
    rows = [line.split() for line in refs.read_text().splitlines() if line]
    if not rows:
        return
    if not os.environ.get("SPECKIT_GIT_RUN"):
        commits = [
            commit
            for _, new, _, old in rows
            if set(new) != {"0"}
            for commit in git(
                "rev-list", new, *([f"^{old}"] if set(old) != {"0"} else [])
            ).splitlines()
        ]
        if (
            os.environ.get("SPECKIT_TRIVIAL") == "1"
            or commits
            and all(
                own_work(
                    git(
                        "diff-tree",
                        "--no-commit-id",
                        "--name-only",
                        "-r",
                        "--no-renames",
                        commit,
                    ).splitlines()
                )
                for commit in commits
            )
        ):
            return
        raise ValueError(
            "This push holds commits that no native step made. Push a trivial task's commits with: SPECKIT_TRIVIAL=1 git push"
        )
    active_stage("push")
    remote = destination()
    if not remote or url != git("remote", "get-url", "--push", remote):
        raise ValueError(
            "The push destination differs from the workflow's owned remote."
        )
    if len(rows) != 1 or len(rows[0]) != 4:
        raise ValueError("Native publication updates one main ref.")
    _, new, ref, old = rows[0]
    if ref != "refs/heads/main" or new != git("rev-parse", "HEAD") or set(old) == {"0"}:
        raise ValueError(
            "Native publication must advance the existing main ref to the current revision."
        )
    subprocess.run(["git", "merge-base", "--is-ancestor", old, new], check=True)


def attached_repository(url: str) -> Path | None:
    match = re.match(r"(.*/projects/p-[^/]+/repo)(?:/|$)", str(Path.cwd()))
    if match is None:
        return None
    attached = Path(match[1])
    named = {
        remote_slug(git("-C", str(attached), "remote", "get-url", name))
        for name in git("-C", str(attached), "remote").splitlines()
    }
    if remote_slug(url) not in named:
        raise ValueError(
            f"The Open Math project repository {attached} has no remote that names {remote_slug(url)}."
        )
    return attached


def request_platform_push(
    run: str, remote: str, url: str, revision: str, attached: Path
) -> None:
    hook = Path(git("rev-parse", "--git-path", "hooks/pre-push"))
    if os.access(hook, os.X_OK):
        subprocess.run(
            [str(hook.resolve()), remote, url],
            input=f"HEAD {revision} refs/heads/main {git('rev-parse', 'FETCH_HEAD')}\n",
            text=True,
            stdout=sys.stderr,
            check=True,
        )
    steps = [
        f"github_push {json.dumps({'branch': 'main', 'commit': revision})}",
        f"speckit-flow resume {run}",
    ]
    if git("rev-parse", "--path-format=absolute", "--git-common-dir") != git(
        "-C", str(attached), "rev-parse", "--path-format=absolute", "--git-common-dir"
    ):
        steps.insert(
            0,
            shlex.join(
                ["git", "-C", str(attached), "fetch", str(Path.cwd()), revision]
            ),
        )
    raise ValueError(
        f"An Open Math project publishes through the platform. Remote main lacks {revision}. Do these in order; github_push is the platform's agent tool, the other lines are shell commands:\n"
        + "\n".join(steps)
    )


def execute(operation: str) -> None:
    remote = destination()
    validating = operation == "commit" and os.environ.get("SPECKIT_GIT_STEP") in {
        "git-commit-tasks",
        "git-commit-repair-artifacts",
        "git-commit-write-tasks",
    }
    split = None
    if (
        operation == "commit"
        and os.environ.get("SPECKIT_GIT_STEP") == "git-commit-write-tasks"
    ):
        split = decomposition_write(active_stage(operation)[0])
    elif validating:
        run, _ = active_stage(operation)
        state = json.loads((RUNS / run / "state.json").read_text())
        if not state["inputs"].get("task_ids") or remote is None:
            validate_plan(run, git("write-tree") if remote else "worktree")
    if remote is None:
        if os.environ.get("SPECKIT_GIT_STEP") == "git-commit-execute":
            run, _ = active_stage(operation)
            if has_task_list(json.loads((RUNS / run / "state.json").read_text())):
                print(json.dumps(record_delivered_unit(run)))
                return
        print(
            json.dumps(
                {
                    "skipped": "repository uses its existing delivery path",
                    **({"split": split} if split else {}),
                }
            )
        )
        return
    run, step = active_stage(operation)
    url = git("remote", "get-url", "--push", remote)
    os.environ["SPECKIT_GIT_REMOTE_URL"] = url
    if git("symbolic-ref", "--short", "HEAD") != "main":
        raise ValueError("Use main for native Git operations.")
    suffix = step.removeprefix("git-commit-").removeprefix("git-push-")
    if suffix in {
        "execute",
        "write",
        "transfer",
        "develop-subject",
        "independent-review",
        "audit-contribution",
    }:
        state_now = json.loads((RUNS / run / "state.json").read_text())
        workflow_now, identity_now, feature_now, tasks_now = run_context(run, state_now)
        if workflow_now in IMPLEMENTATION_WORKFLOWS:
            require_commission(
                workflow=workflow_now,
                identity=identity_now,
                feature=feature_now,
                tasks=tasks_now,
                run_id=run,
                attempted=f"native Git checkpoint {step} for {run}",
            )
    if operation == "commit":
        message_path = RUNS / run / "commit-message.txt"
        state = json.loads((RUNS / run / "state.json").read_text())
        if "git-commit-execute" in step.split(":") and has_task_list(state):
            message = message_path.read_text().strip() if message_path.is_file() else ""
            if not message:
                raise ValueError(
                    f"Write the commit message of the bound unit in {message_path}, then: speckit-flow resume {run}"
                )
            result = commit_unit(run, step, message)
            message_path.unlink()
            print(json.dumps(result))
            return
        if split is not None:
            message = message_path.read_text().strip() if message_path.is_file() else ""
            if not message:
                raise ValueError(
                    f"Write the commit message of the split in {message_path}, then: speckit-flow resume {run}"
                )
            trailers = f"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\nSpec-Kit-Replaces: {', '.join(split['replaces']) or 'work unit'}\n"
            result = commit_paths(
                message + trailers, [*split["paths"], *publish_timing()]
            )
            message_path.unlink()
            print(
                json.dumps(
                    {
                        **result,
                        "replaces": split["replaces"],
                        "replacements": split["replacements"],
                    }
                )
            )
            return
        if state["workflow_id"] == "owner-sdd" and state["inputs"].get("task_ids"):
            listing = RUNS / run / "commit-paths.txt"
            if not listing.exists() and not message_path.exists():
                if validating:
                    validate_plan(run, "HEAD")
                print(json.dumps({"commit": None}))
                return
            if (
                not listing.is_file()
                or not message_path.is_file()
                or not message_path.read_text().strip()
            ):
                raise ValueError(
                    "List the run's attributable staged paths in commit-paths.txt and write commit-message.txt."
                )
            paths = sorted(
                {
                    line.strip()
                    for line in listing.read_text().splitlines()
                    if line.strip()
                }
            )
            staged = set(
                git("diff", "--cached", "--name-only", "--no-renames").splitlines()
            )
            if not paths or not set(paths) <= staged:
                raise ValueError(
                    "The scoped checkpoint requires exactly its own staged paths."
                )
            message = (
                message_path.read_text().strip()
                + f"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n"
            )
            result = commit_paths(
                message, [*paths, *publish_timing()], run if validating else None
            )
            message_path.unlink()
            listing.unlink()
            print(json.dumps(result))
            return
        changed = subprocess.run(["git", "diff", "--cached", "--quiet"]).returncode
        if changed == 0:
            print(json.dumps({"commit": None}))
            return
        if changed != 1:
            raise ValueError("Cannot read the staged changes.")
        message = message_path.read_text().strip()
        if not message:
            raise ValueError(
                "Write the commit message in the native run's commit-message.txt."
            )
        message += f"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n"
        publish_timing()
        result = commit_index(message)
        message_path.unlink()
        print(json.dumps(result))
    elif held := held_milestone(run, step):
        print(json.dumps({"held": held}))
    else:
        replace_unit(run, step)
        attempt = RUNS / run / "push-attempt.json"
        attempt.write_text(json.dumps({"step": step}) + "\n")
        published = merge_incoming(url, run, step)
        if published is None:
            revision = git("rev-parse", "HEAD")
            if subprocess.run(
                ["git", "merge-base", "--is-ancestor", revision, "FETCH_HEAD"]
            ).returncode:
                attached = attached_repository(url)
                if attached is None:
                    subprocess.run(
                        ["git", "push", remote, "HEAD:refs/heads/main"],
                        stdout=sys.stderr,
                        check=True,
                    )
                else:
                    request_platform_push(run, remote, url, revision, attached)
        else:
            revision = published
        git("fetch", url, "refs/heads/main")
        subprocess.run(
            ["git", "merge-base", "--is-ancestor", revision, "FETCH_HEAD"], check=True
        )
        attempt.unlink()
        print(json.dumps({"published": revision}))


if __name__ == "__main__":
    try:
        os.chdir(git("rev-parse", "--show-toplevel"))
        operation = Operation(next(iter(sys.argv[1:]), ""))
        match operation:
            case Operation.GUARD_COMMIT:
                guard_commit()
            case Operation.GUARD_PUSH:
                guard_push(sys.argv[2], Path(sys.argv[3]))
            case Operation.BIND:
                bind(
                    sys.argv[2],
                    sys.argv[3] or None if len(sys.argv) > 3 else None,
                    sys.argv[4] or None if len(sys.argv) > 4 else None,
                )
            case Operation.ASSIGN:
                print(json.dumps(assign(sys.argv[2], set(sys.argv[3:]))))
            case Operation.ADMIT:
                admit_unit(sys.argv[2], sys.argv[3], sys.argv[4])
            case Operation.VALIDATE:
                print(
                    json.dumps(
                        validate_plan(
                            os.environ["SPECKIT_GIT_RUN"],
                            "HEAD" if destination() else "worktree",
                        )
                    )
                )
            case Operation.PREPARE:
                sys.exit(prepare_focused())
            case Operation.STAGE_UNIT:
                stage_unit(sys.argv[2], sys.argv[3], sys.argv[4:])
            case Operation.GUARD_COMMISSION:
                guard_commission()
            case Operation.COMMIT | Operation.PUSH:
                execute(operation)
            case _:
                assert_never(operation)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        print(f"Spec Kit Git gate refused: {error}", file=sys.stderr)
        print(
            "Read AGENTS.md, 'Workflow-owned Git checkpoints' (chat-on-steroids), "
            "and ~/ai/spec-kit/workflows/README.md#native-git-checkpoints. "
            "Inspect the existing run with speckit-flow next RUN_ID; do not bypass the hook.",
            file=sys.stderr,
        )
        sys.exit(1)
