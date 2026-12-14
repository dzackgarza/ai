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
from enum import StrEnum
from pathlib import Path
from typing import assert_never

TARGET = "dzackgarza/chat-on-steroids"
RUNS = Path(".specify/workflows/runs")
DEFINITIONS = "spec-kit/workflows/"
TASK_ROUTES = {"feature", "revise", "plan", "checklist", "tasks", "analyze"}
UNIT = re.compile(r"### Unit (\S+): (.+)")
BOX = re.compile(r"- \[([ xX])\] \**(T\d+[a-z]?)\b")
END = "<!-- itree-task-document:v1:end -->"


class PlanWorkflow(StrEnum):
    OWNER = "owner-sdd"
    DECOMPOSE = "decompose"


class Operation(StrEnum):
    GUARD_COMMIT = "guard-commit"
    GUARD_PUSH = "guard-push"
    BIND = "bind"
    ASSIGN = "assign"
    VALIDATE = "validate-tasks"
    PREPARE = "prepare-focused"
    COMMIT = "commit"
    PUSH = "push"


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


def active_stage(operation: str) -> tuple[str, str]:
    run = os.environ.get("SPECKIT_GIT_RUN", "")
    step = os.environ.get("SPECKIT_GIT_STEP", "")
    if not re.fullmatch(r"[a-f0-9-]+", run) or not step.startswith(f"git-{operation}-"):
        raise ValueError("Use the current native Spec Kit workflow stage, not raw git or a trivial declaration.")
    state = json.loads((RUNS / run / "state.json").read_text())
    current = state.get("current_step_id", "")
    if state.get("run_id") != run or state.get("workflow_id") not in {"owner-sdd", "writing", "source-transfer", "mathematical-monograph", "decompose"} or state.get("status") != "running" or step not in current.split(":"):
        raise ValueError(f"Native workflow {run} is not executing {step}; its state is {state.get('status')} at {current}.")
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
            found[-1]["paths"] = [path.strip() for path in line.removeprefix("Paths:").split(",") if path.strip()]
        elif found and line.startswith("Focused preparation:"):
            if "preparation" in found[-1]:
                raise ValueError("Declare one focused preparation recipe per planned unit.")
            found[-1]["preparation"] = line.removeprefix("Focused preparation:").strip()
    for unit, boxes in zip(found, members):
        if boxes != unit["tasks"] or not unit["paths"]:
            raise ValueError(f"Check paths and task membership in unit {unit['unit']} {unit['tasks']}, found {boxes}")
    return found


def unchecked(text: str) -> set[str]:
    return {box[2] for box in map(BOX.match, text.splitlines()) if box and box[1] == " "}


def staged_matching(patterns: list[str]) -> set[str]:
    if not patterns:
        return set()
    return set(git("diff", "--cached", "--name-only", "--no-renames", "--", *(f":(glob){pattern}" for pattern in patterns)).splitlines())


def task_list(run: str, state: dict, supplied: str | None) -> Path:
    route = state["step_results"].get("intake", {}).get("output", {}).get("choice")
    if route not in TASK_ROUTES:
        raise ValueError(f"Run {run} is on the {route} route, which has no task list and needs no binding.")
    record = RUNS / run / "feature"
    if supplied:
        record.write_text(supplied + "\n")
    unit = Path(state["inputs"]["work_unit"])
    if not unit.is_absolute() and (unit / "tasks.md").is_file():
        return unit / "tasks.md"
    if not record.is_file():
        raise ValueError(f"Run {run} names no feature directory. Supply it: speckit-flow bind {run} --feature FEATURE_DIRECTORY")
    path = Path(record.read_text().strip()) / "tasks.md"
    if not path.is_file():
        raise ValueError(f"Run {run} has no task list: {path} does not exist.")
    return path


def task_documents(revision: str, target: str | None = None, candidate: str | None = None) -> dict:
    if revision == "worktree":
        paths = {str(path) for path in Path("specs").glob("*/tasks.md")}
    else:
        paths = {path for path in git("ls-tree", "-r", "--name-only", revision, "--", "specs").splitlines()
                 if re.fullmatch(r"specs/[^/]+/tasks\.md", path)}
    if target:
        paths.add(target)
    documents = {}
    for path in sorted(paths):
        if path == target and candidate is not None:
            source = candidate
        elif revision == "worktree":
            source = Path(path).read_text()
        else:
            source = git("show", f"{revision}:{path}")
        if path != target and "<!-- itree-task-document:" not in source:
            continue
        try:
            documents[path] = {"source": source, "units": units(source)}
        except ValueError as error:
            raise ValueError(f"{path} {error}. Check the itree v1 plan.") from error
    return documents


def task_graph(run: str, target: str, revision: str, candidate: str | None = None) -> dict:
    documents = task_documents(revision, target, candidate)
    project = Path(__file__).resolve().parent
    result = subprocess.run(
        ["uv", "run", "--locked", "--project", project, "python", project / "task_graph.py"],
        input=json.dumps({"target": target, "documents": documents, "output": str(RUNS / run / "dependencies.dot")}),
        text=True, capture_output=True,
    )
    if result.returncode:
        raise ValueError(result.stderr.strip())
    return json.loads(result.stdout)


def assign(repository: str, busy: set[str]) -> dict:
    from itree.cli import GithubApi, build_dag, get_repo_root
    from itree.readiness import ready_work_units
    from task_graph import validate

    repo, root = get_repo_root(repository)
    dag = build_dag(repo)
    pending = GithubApi.from_repo_ref(repo).pending_closing_prs()
    revision = git("rev-parse", "HEAD")
    with tempfile.TemporaryDirectory() as temporary:
        graph = validate(None, task_documents(revision), str(Path(temporary) / "dependencies.dot"))
    states = [json.loads(path.read_text()) for path in sorted(RUNS.glob("*/state.json"))]
    superseded = {state["inputs"].get("supersedes") for state in states}
    runs = {}
    for state in states:
        if state["workflow_id"] != "owner-sdd" or state["status"] == "completed" or state["run_id"] in superseded:
            continue
        directory = RUNS / state["run_id"]
        names = {state["inputs"]["work_unit"].casefold()}
        if (directory / "feature").exists():
            names.add((directory / "feature").read_text().strip().casefold())
        binding = directory / "binding.json"
        bound = json.loads(binding.read_text()) if binding.exists() else None
        if bound:
            names.add(bound["feature"].casefold())
        runs[directory] = names, state, bound
    skipped = {}
    for node in ready_work_units(dag.materialize_root(root), dag):
        if node.issue.repository_slug.casefold() != repo.slug.casefold() or node.issue.number in pending:
            continue
        issue = f"{repo.slug.casefold()}#{node.issue.number}"
        unit = graph["ready_by_issue"].get(issue)
        if not unit:
            skipped[issue] = graph["waiting"].get(issue, ["No local task plan"]) or ["No unfinished unit"]
            continue
        feature = unit["feature"]
        names = {issue, feature.casefold(), node.issue.html_url.casefold()}
        owners = [directory for directory, (identities, _, _) in runs.items() if identities & names]
        if feature in busy or len(owners) > 1:
            skipped[issue] = [f"{feature} unavailable", *[owner.name for owner in owners]]
            continue
        result = {"issue": issue, "base_sha": revision, "skipped": skipped}
        if not owners:
            return {**result, **unit, "run_id": None, "command": f"speckit-flow start {issue}"}
        directory = owners[0]
        _, state, bound = runs[directory]
        block = directory / "block"
        reason = block.read_text().strip() if block.exists() else state["inputs"].get("block_reason")
        if reason or (directory / "holder").exists() or state["status"] not in {"paused", "failed"}:
            skipped[issue] = [directory.name, reason or "Run occupied"]
            continue
        if bound:
            selected = {k: v for k, v in bound.items() if k not in {"feature", "base_sha", "returned"}}
            if bound["feature"] != feature or selected not in graph["ready"][f"{feature}/tasks.md"]:
                skipped[issue] = [directory.name, "Bound unit unavailable"]
                continue
            unit = {"feature": feature, **selected}
        return {**result, **unit, "run_id": directory.name, "command": f"speckit-flow next {directory.name}"}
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
    return task_graph(run, str(path), revision)


def returned_unit(head: str, candidate: str) -> dict:
    if candidate == head:
        return {}
    prefix, marker, suffix = head.partition(END)
    if marker and candidate.startswith(prefix) and candidate.endswith(marker + suffix):
        addition = candidate[len(prefix):-len(marker + suffix)]
        extra = units(addition)
        if len(extra) == 1 and set(extra[0]["tasks"]) == unchecked(addition):
            return {"returned": hashlib.sha256(addition.encode()).hexdigest()}
    raise ValueError("Only a new unchecked unit may be inserted before the itree end marker.")


def replaced_by_decomposition(state: dict, binding: dict, feature: str, planned: list[dict]) -> bool:
    consumed = state["inputs"].get("decompositions", "")
    if not consumed or state["status"] != "paused" or "execute" not in state["current_step_id"].split(":"):
        return False
    if binding["feature"] != feature or any(set(binding["tasks"]) & set(unit["tasks"]) for unit in planned):
        return False
    child_id = consumed.rsplit(",", 1)[-1]
    child = json.loads((RUNS / child_id / "state.json").read_text())
    return (
        child["workflow_id"] == "decompose"
        and child["status"] == "completed"
        and child["inputs"]["parent_run"] == state["run_id"]
        and child["inputs"]["feature_directory"] == feature
        and child["inputs"]["task_ids"].split(",") == binding["tasks"]
        and child["step_results"]["plan-decomposition"]["output"]["choice"] == "decomposed"
    )


def bind(run: str, supplied: str | None) -> None:
    state = json.loads((RUNS / run / "state.json").read_text())
    binding = RUNS / run / "binding.json"
    previous = json.loads(binding.read_text()) if binding.exists() else None
    path = task_list(run, state, None if previous is not None else supplied)
    text = path.read_text().strip()
    planned = units(text)
    if previous is not None and (
        (supplied and Path(supplied) != path.parent)
        or not replaced_by_decomposition(state, previous, str(path.parent), planned)
    ):
        raise ValueError(f"A binding is open in {binding}. Commit its unit before the next binding.")
    base = git("rev-parse", "HEAD")
    returned = returned_unit(git("show", f"{base}:{path}"), text)
    graph = task_graph(run, str(path), base, text)
    if not graph["ready"]:
        raise ValueError("\n".join(graph["waiting"]) or f"{path} has no unfinished unit.")
    unit = graph["ready"][0]
    if returned and unit != planned[-1]:
        raise ValueError(f"Complete the ready unit {unit['unit']} before adding another unit.")
    record = {**unit, **returned, "base_sha": base, "feature": str(path.parent)}
    binding.write_text(json.dumps(record) + "\n")
    print(json.dumps(record))


def prepare_focused() -> int:
    run = os.environ.get("SPECKIT_PREPARE_RUN", "")
    if not re.fullmatch(r"[a-f0-9-]+", run):
        raise ValueError("Request focused preparation from the native execute gate.")
    directory = RUNS / run
    state = json.loads((directory / "state.json").read_text())
    if (
        state["run_id"] != run or state["workflow_id"] != "owner-sdd"
        or state["status"] != "running"
        or "prepare-focused" not in state["current_step_id"].split(":")
    ):
        raise ValueError("Focused preparation belongs to the running native prepare-focused step.")
    binding_path = directory / "binding.json"
    if not binding_path.is_file():
        raise ValueError("Bind the planned unit before requesting focused preparation.")
    binding = json.loads(binding_path.read_text())
    tasks = f"{binding['feature']}/tasks.md"
    planned = units(git("show", f"{binding['base_sha']}:{tasks}"))
    unit = next((u for u in planned if u["unit"] == binding["unit"] and u["tasks"] == binding["tasks"]), None)
    if unit is None or not unit.get("preparation"):
        raise ValueError("The bound unit has no committed focused preparation declaration.")
    command = shlex.split(unit["preparation"])
    if len(command) < 2 or command[0] != "just" or command[1].startswith("-") or "=" in command[1]:
        raise ValueError("Focused preparation must name a planned just recipe and its arguments.")
    start = time.monotonic()
    result = subprocess.run(
        ["timeout", "--kill-after=5s", "300s", *command],
        capture_output=True, text=True, errors="replace",
    )
    evidence = {
        "unit": binding["unit"], "tasks": binding["tasks"], "command": command,
        "elapsed_seconds": time.monotonic() - start,
        "exit_code": result.returncode, "stdout": result.stdout, "stderr": result.stderr,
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


def unit_paths(run: str, binding: dict) -> tuple[list[str], list[str]]:
    listing = RUNS / run / "commit-paths.txt"
    if not listing.is_file():
        raise ValueError(f"Write the files of unit {binding['unit']}, one per line, in {listing}, then: speckit-flow resume {run}")
    listed = sorted({line.strip() for line in listing.read_text().splitlines() if line.strip()})
    tasks_path = f"{binding['feature']}/tasks.md"
    bound = set(binding["tasks"])
    head = git("show", f"HEAD:{tasks_path}")
    staged_tasks = git("show", f":{tasks_path}")
    expected = tick(staged_tasks, bound, " ")
    returned = returned_unit(head, expected)
    if returned.get("returned") != binding.get("returned") or staged_tasks != tick(expected, bound, "x"):
        raise ValueError(f"The staged {tasks_path} changes more than the boxes of {', '.join(binding['tasks'])}.")
    left = sorted(bound & unchecked(staged_tasks))
    if left:
        raise ValueError(f"The staged {tasks_path} does not check {', '.join(left)}.")
    graph = task_graph(run, tasks_path, "HEAD", expected)
    selected = {key: value for key, value in binding.items() if key not in {"feature", "base_sha", "returned"}}
    if selected not in graph["ready"]:
        raise ValueError(f"{tasks_path} {binding['tasks']} is no longer ready. " + " ".join(graph["waiting"]))
    if any(re.fullmatch(r"specs/[^/]+/tasks\.md", path) and path != tasks_path for path in listed):
        raise ValueError(f"The unit can change only its own task list {tasks_path}.")
    staged = set(git("diff", "--cached", "--name-only", "--no-renames").splitlines())
    for path in listed:
        if path not in staged:
            raise ValueError(f"{path} is listed in {listing.name} and has no staged change.")
    own = staged_matching(binding["paths"])
    open_tasks = unchecked(head)
    owners = {path: [] for path in listed}
    for unit in units(staged_tasks):
        for path in staged_matching(unit["paths"]) & set(listed):
            owners[path].append(unit)
    for path in listed:
        if path not in own and owners[path] and all(open_tasks & set(unit["tasks"]) for unit in owners[path]):
            raise ValueError(f"{path} belongs to unit {', '.join(unit['unit'] for unit in owners[path])}, which has not landed. Remove it from {listing.name} and unstage it.")
    return list(dict.fromkeys([*listed, tasks_path])), [path for path in listed if not owners[path]]


def commit_index(message: str, env: dict[str, str] | None = None) -> dict[str, str]:
    parent = git("rev-parse", "HEAD")
    before = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
    subprocess.run(["git", "commit", "-F", "-"], input=message, text=True, env=env, stdout=sys.stderr, check=True)
    tree = subprocess.check_output(["git", "write-tree"], env=env, text=True).strip()
    revision = git("rev-parse", "HEAD")
    if git("show", "-s", "--format=%T", revision) != tree or git("show", "-s", "--format=%P", revision) != parent:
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


def commit_unit(run: str, step: str, message: str) -> dict:
    binding_path = RUNS / run / "binding.json"
    if not binding_path.is_file():
        raise ValueError(f"No unit is bound. Run speckit-flow bind {run}, then speckit-flow resume {run}.")
    binding = json.loads(binding_path.read_text())
    paths, undeclared = unit_paths(run, binding)
    body = message
    trailers = [f"Spec-Kit-Run: {run}", f"Spec-Kit-Step: {step}", f"Spec-Kit-Tasks: {', '.join(binding['tasks'])}"]
    if undeclared:
        trailers.append(f"Spec-Kit-Undeclared: {', '.join(undeclared)}")
    index = Path(git("rev-parse", "--git-path", "speckit-unit-index")).resolve()
    env = {**os.environ, "GIT_INDEX_FILE": str(index)}
    raw = git("diff", "--cached", "--raw", "--no-abbrev", "--no-renames", "-z", "--", *paths).split("\0")
    entries = "".join(f"{meta.split()[1]} {meta.split()[3]}\t{path}\n" for meta, path in zip(raw[0::2], raw[1::2]))
    try:
        subprocess.run(["git", "read-tree", "HEAD"], env=env, check=True)
        subprocess.run(["git", "update-index", "--index-info"], input=entries, text=True, env=env, check=True)
        result = commit_index(body + "\n\n" + "\n".join(trailers) + "\n", env)
    finally:
        index.unlink(missing_ok=True)
    with (RUNS / run / "units.jsonl").open("a") as ledger:
        ledger.write(json.dumps({"unit": binding["unit"], "tasks": binding["tasks"], "sha": result["commit"]}) + "\n")
    binding_path.unlink()
    (RUNS / run / "commit-paths.txt").unlink()
    return {**result, "unit": binding["unit"], "tasks": binding["tasks"]}


def merge_incoming(url: str) -> None:
    git("fetch", url, "refs/heads/main")
    head = git("rev-parse", "HEAD")
    target = git("rev-parse", "FETCH_HEAD")
    if subprocess.run(["git", "merge-base", "--is-ancestor", target, head]).returncode == 0:
        return
    if subprocess.run(["git", "merge-base", "--is-ancestor", head, target]).returncode:
        merged = subprocess.run(["git", "merge-tree", "--write-tree", head, target], capture_output=True, text=True)
        if merged.returncode:
            raise ValueError(f"The remote main {target} conflicts with {head}:\n{merged.stdout}")
        target = git("commit-tree", merged.stdout.split()[0], "-p", head, "-p", target, "-m", "Merge remote main")
    subprocess.run(["git", "read-tree", "-m", "-u", head, target], stdout=sys.stderr, check=True)
    git("update-ref", "-m", "speckit: merge remote main", "refs/heads/main", target, head)


def own_work(paths: list[str]) -> bool:
    return os.environ.get("SPECKIT_TRIVIAL") == "1" or bool(paths) and all(path.startswith(DEFINITIONS) for path in paths)


def guard_commit() -> None:
    if destination() is None and not os.environ.get("SPECKIT_GIT_RUN"):
        return
    if not os.environ.get("SPECKIT_GIT_RUN") and own_work(git("diff", "--cached", "--name-only", "--no-renames").splitlines()):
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
    if not os.environ.get("SPECKIT_GIT_RUN"):
        commits = [commit for _, new, _, old in rows if set(new) != {"0"}
                   for commit in git("rev-list", new, *([f"^{old}"] if set(old) != {"0"} else [])).splitlines()]
        if os.environ.get("SPECKIT_TRIVIAL") == "1" or commits and all(own_work(git("diff-tree", "--no-commit-id", "--name-only", "-r", "--no-renames", commit).splitlines()) for commit in commits):
            return
        raise ValueError("This push holds commits that no native step made. Push a trivial task's commits with: SPECKIT_TRIVIAL=1 git push")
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


def execute(operation: str) -> None:
    remote = destination()
    if operation == "commit" and os.environ.get("SPECKIT_GIT_STEP") in {
        "git-commit-tasks", "git-commit-repair-artifacts", "git-commit-write-tasks",
    }:
        run, _ = active_stage(operation)
        validate_plan(run, git("write-tree") if remote else "worktree")
    if remote is None:
        print(json.dumps({"skipped": "repository uses its existing delivery path"}))
        return
    run, step = active_stage(operation)
    url = git("remote", "get-url", "--push", remote)
    os.environ["SPECKIT_GIT_REMOTE_URL"] = url
    if git("symbolic-ref", "--short", "HEAD") != "main":
        raise ValueError("Use main for native Git operations.")
    if operation == "commit":
        message_path = RUNS / run / "commit-message.txt"
        state = json.loads((RUNS / run / "state.json").read_text())
        if "git-commit-execute" in step.split(":") and state["step_results"].get("intake", {}).get("output", {}).get("choice") in TASK_ROUTES:
            message = message_path.read_text().strip() if message_path.is_file() else ""
            if not message:
                raise ValueError(f"Write the commit message of the bound unit in {message_path}, then: speckit-flow resume {run}")
            result = commit_unit(run, step, message)
            message_path.unlink()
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
            raise ValueError("Write the commit message in the native run's commit-message.txt.")
        message += f"\n\nSpec-Kit-Run: {run}\nSpec-Kit-Step: {step}\n"
        result = commit_index(message)
        message_path.unlink()
        print(json.dumps(result))
    else:
        merge_incoming(url)
        revision = git("rev-parse", "HEAD")
        subprocess.run(["git", "push", remote, "HEAD:refs/heads/main"], stdout=sys.stderr, check=True)
        git("fetch", url, "refs/heads/main")
        subprocess.run(["git", "merge-base", "--is-ancestor", revision, "FETCH_HEAD"], check=True)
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
                bind(sys.argv[2], next(iter(sys.argv[3:]), None))
            case Operation.ASSIGN:
                print(json.dumps(assign(sys.argv[2], set(sys.argv[3:]))))
            case Operation.VALIDATE:
                print(json.dumps(validate_plan(os.environ["SPECKIT_GIT_RUN"], "HEAD" if destination() else "worktree")))
            case Operation.PREPARE:
                sys.exit(prepare_focused())
            case Operation.COMMIT | Operation.PUSH:
                execute(operation)
            case _:
                assert_never(operation)
    except (ValueError, KeyError, OSError, subprocess.CalledProcessError) as error:
        print(f"Spec Kit Git gate refused: {error}", file=sys.stderr)
        print("Read AGENTS.md, 'Workflow-owned Git checkpoints' (chat-on-steroids), "
              "and ~/ai/spec-kit/workflows/README.md#native-git-checkpoints. "
              "Inspect the existing run with speckit-flow next RUN_ID; do not bypass the hook.",
              file=sys.stderr)
        sys.exit(1)
