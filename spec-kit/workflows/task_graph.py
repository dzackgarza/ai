import json
import re
import subprocess
import sys
from pathlib import Path

import networkx as nx
from itree.models import QualifiedTaskRef, TaskRecord, TreeNode
from itree.validate import is_grouping_issue
from itree.tasks import TaskWireFailure, parse_task_document
from flow import decide


def issue_head(tree: TreeNode, repository: str) -> str | None:
    """Read the full local preorder before itree filters blocked or closing issues."""
    order = []

    def visit(node: TreeNode, closed_parent: str | None = None) -> None:
        issue = node.issue
        if issue.repository_slug.casefold() != repository.casefold() or issue.is_pull_request:
            return
        if closed_parent and issue.is_open:
            raise ValueError(f"{closed_parent} is closed above unfinished {issue.html_url}")
        if is_grouping_issue(issue.title):
            for child in node.children:
                visit(child, closed_parent if issue.is_open else issue.html_url)
        elif node.children:
            raise ValueError(f"Work unit {issue.html_url} contains child issues")
        else:
            order.append((issue.html_url, not issue.is_open))

    visit(tree)
    return decide("ordered-head", order)


def check_cycles(graph: nx.DiGraph, kind: str) -> None:
    if not nx.is_directed_acyclic_graph(graph):
        cycle = nx.find_cycle(graph)
        raise ValueError(f"{kind} cycle involving " + ", ".join(node for node, _ in cycle))


def write_graph(graph: nx.DiGraph, path: Path) -> None:
    lines = [f"  {json.dumps(node)};" for node in graph]
    lines.extend(f"  {json.dumps(a)} -> {json.dumps(b)};" for a, b in graph.edges)
    dot = "digraph tasks {\n" + "\n".join(lines) + "\n}\n"
    subprocess.run(["dot", "-Tdot", "-o", path], input=dot, text=True, check=True)
    subprocess.run(["acyclic", "-n", path], check=True)


def validate(target: str | None, documents: dict, output: str) -> dict:
    owners: dict[str, list[str]] = {}
    records: dict[str, TaskRecord] = {}
    heads: dict[str, str | None] = {}
    groups: dict[str, str] = {}
    tasks = nx.DiGraph()
    units = nx.DiGraph()
    for path, document in documents.items():
        source = document["source"]
        parsed = parse_task_document(source)
        if isinstance(parsed, TaskWireFailure):
            raise ValueError(f"{path} {parsed.task_id or ''} {parsed.reason}: {parsed.detail}")
        if not parsed.wrapped or not parsed.tasks:
            raise ValueError(f"{path} requires itree v1 task records. Return it to planning.")
        title = source.partition("\n")[0]
        issues = re.findall(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/([1-9]\d*)\b", title)
        if len(issues) > 1:
            raise ValueError(f"{path} names multiple owning issues")
        if issues:
            repo, number = issues[0]
            owners.setdefault(f"{repo.lower()}#{number}", []).append(path)
        heads[path] = decide("ordered-head", [
            (f"{path}:{task.id}", task.state == "complete") for task in parsed.tasks
        ])
        for task in parsed.tasks:
            records[f"{path}:{task.id}"] = task
        ids = [task for unit in document["units"] for task in unit["tasks"]]
        if ids != [task.id for task in parsed.tasks]:
            raise ValueError(f"{path} unit membership differs from the itree records")
        for unit in document["units"]:
            group = f"{path} unit {unit['unit']} ({', '.join(unit['tasks'])})"
            members = [f"{path}:{task}" for task in unit["tasks"]]
            if len({records[node].state for node in members}) != 1:
                raise ValueError(f"Partially completed {group}")
            for node in members:
                groups[node] = group
    tasks.add_nodes_from(records)
    for node, task in records.items():
        for ref in task.prerequisites:
            provider = node.rsplit(":", 1)[0]
            if isinstance(ref, QualifiedTaskRef):
                issue = ref.issue_ref.slug.lower()
                matches = owners.get(issue, [])
                if len(matches) != 1:
                    raise ValueError(f"{node} requires {issue}:{ref.task_id}, found {len(matches)} local providers {matches}")
                provider = matches[0]
            dependency = f"{provider}:{ref.task_id}"
            if dependency not in records:
                raise ValueError(f"{node} requires missing {dependency}")
            if tasks.has_edge(dependency, node):
                raise ValueError(f"{node} repeats prerequisite {dependency}")
            tasks.add_edge(dependency, node)
            if groups[node] != groups[dependency]:
                units.add_edge(groups[dependency], groups[node])
            elif records[dependency].order >= task.order:
                raise ValueError(f"{dependency} must precede {node} in {groups[node]}")
            if task.state == "complete" and records[dependency].state != "complete":
                raise ValueError(f"Completed {node} requires unfinished {dependency}")
    check_cycles(tasks, "Task")
    check_cycles(units, "Commit unit")
    for path, document in documents.items():
        order = [groups[f"{path}:{unit['tasks'][0]}"] for unit in document["units"]]
        units.add_edges_from(zip(order, order[1:]))
    check_cycles(units, "Execution order")
    write_graph(tasks, Path(output))
    ready: dict[str, list[dict]] = {}
    waiting: dict[str, list[str]] = {}
    for path, document in documents.items():
        ready[path] = []
        waiting[path] = []
        for unit in document["units"]:
            members = [f"{path}:{task}" for task in unit["tasks"]]
            if members[0] != heads[path]:
                continue
            missing = sorted({dep for node in members for dep in tasks.predecessors(node)
                              if dep not in members and records[dep].state != "complete"})
            if missing:
                waiting[path].append(f"{groups[members[0]]} requires " + ", ".join(missing))
            else:
                ready[path].append(unit)
    by_issue = {}
    for issue, paths in owners.items():
        if len(paths) != 1:
            raise ValueError(f"{issue} has multiple local plans {paths}")
        path = paths[0]
        if ready[path]:
            by_issue[issue] = {"feature": str(Path(path).parent), **ready[path][0]}
    if target is None:
        return {"ready_by_issue": by_issue, "ready": ready,
                "feature_by_issue": {issue: str(Path(paths[0]).parent) for issue, paths in owners.items()}, "waiting": {
            issue: waiting[paths[0]] for issue, paths in owners.items() if issue not in by_issue
        }}
    return {"ready": ready[target], "waiting": waiting[target], "ready_by_issue": by_issue}


def replacement(target: str, documents: dict, base: dict, replaced: list[str], reviewed: list[str]) -> dict:
    def records(source: str, path: str) -> list[TaskRecord]:
        parsed = parse_task_document(source)
        if isinstance(parsed, TaskWireFailure):
            raise ValueError(f"{path} {parsed.task_id or ''} {parsed.reason}: {parsed.detail}")
        return list(parsed.tasks)

    if target not in documents:
        raise ValueError(f"The approved split does not change {target}.")
    if not replaced:
        if base[target].strip():
            raise ValueError(f"{target} exists; the decomposition of a whole work unit creates a new task list.")
        created = records(documents[target]["source"], target)
        unreviewed = [task.id for task in created if task.id not in reviewed]
        if not created or unreviewed or any(task.state == "complete" for task in created):
            raise ValueError(f"{target} must hold only unfinished subtasks of the reviewed decomposition.md; unreviewed: {', '.join(unreviewed) or 'none'}.")
        return {"replaces": [], "replacements": [task.id for task in created]}
    before = {task.id: task for task in records(base[target], target)}
    legacy = {} if before else dict.fromkeys(re.findall(r"(?m)^- \[[ xX]\] \**(T[0-9]+[a-z]?)\b", base[target]))
    after = records(documents[target]["source"], target)
    after_ids = [task.id for task in after]
    missing = [task for task in replaced if task not in before and task not in legacy]
    if missing:
        raise ValueError(f"{target} at HEAD has no {', '.join(missing)}.")
    kept = [task for task in replaced if task in after_ids]
    if kept:
        raise ValueError(f"{target} still holds the replaced {', '.join(kept)}.")
    added = [task for task in after if task.id not in before and task.id not in legacy]
    if not added:
        raise ValueError(f"{target} holds no replacement subtask.")
    unreviewed = [task.id for task in added if task.id not in reviewed]
    if unreviewed:
        raise ValueError(f"{', '.join(unreviewed)} are not in the reviewed decomposition.md.")
    lost = [task for task in [*before, *legacy] if task not in replaced and task not in after_ids]
    if lost:
        raise ValueError(f"{target} lost the unreplaced {', '.join(lost)}.")
    for task in after:
        if task.id in before:
            old = before[task.id]
            for name in ("state", "requirements", "evidence", "goals", "description", "acceptance"):
                if getattr(old, name) != getattr(task, name):
                    raise ValueError(f"{task.id} {name} changed; the split may change only order and references to the replaced unit.")
    previous = list(before or legacy)
    if not replaced or len(set(replaced)) != len(replaced):
        raise ValueError("Replacement requires one nonempty ordered unit.")
    start = previous.index(replaced[0])
    if previous[start:start + len(replaced)] != replaced:
        raise ValueError("Replaced tasks must form one contiguous ordered unit.")
    expected = previous[:start] + [task.id for task in added] + previous[start + len(replaced):]
    if after_ids != expected or any(task.state == "complete" for task in added):
        raise ValueError("Insert only unfinished replacements at the exact position of their parent.")
    if before and decide("ordered-head", [(task.id, task.state == "complete") for task in before.values()]) != replaced[0]:
        raise ValueError("Only the first unfinished unit may be decomposed.")
    final = added[-1]
    for task in (replaced if before else ()):
        if str(before[task].acceptance) not in str(final.acceptance):
            raise ValueError(f"The acceptance of {task} is not word for word in the last subtask {final.id}.")
    incoming = {str(ref) for task in replaced if task in before for ref in before[task].prerequisites
                if getattr(ref, "task_id", None) not in replaced}
    retained = {str(ref) for task in added for ref in task.prerequisites}
    if incoming - retained:
        raise ValueError(f"The subtasks drop the incoming prerequisites {', '.join(sorted(incoming - retained))}.")
    title = base[target].partition("\n")[0]
    issue = re.findall(r"https://github\.com/([\w.-]+/[\w.-]+)/issues/([1-9]\d*)\b", title)
    owner = f"{issue[0][0]}#{issue[0][1]}".lower() if issue else None
    for path, document in documents.items():
        for task in records(document["source"], path):
            for ref in task.prerequisites:
                local = not isinstance(ref, QualifiedTaskRef) and path == target
                remote = isinstance(ref, QualifiedTaskRef) and owner and ref.issue_ref.slug.lower() == owner
                if (local or remote) and ref.task_id in replaced:
                    raise ValueError(f"{path}:{task.id} still requires the replaced {ref.task_id}.")
    return {"replaces": replaced, "replacements": [task.id for task in added]}


if __name__ == "__main__":
    try:
        data = json.load(sys.stdin)
        if "tree" in data:
            print(json.dumps(issue_head(TreeNode.model_validate(data["tree"]), data["repository"])))
        else:
            print(json.dumps(replacement(**data["replacement"]) if "replacement" in data else validate(**data)))
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        sys.exit(str(error))
